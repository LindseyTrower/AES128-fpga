//------------------------------------------------------------------------------
// Raspberry Pi Pico Lighthouse Firmware (C++)
//------------------------------------------------------------------------------

// This firmware is the template designed to run on the Raspberry Pi Pico microcontroller and interfaces with a Lighthouse FPGA module.

#include <cstdio>
#include <cstdint>
#include <cmath>
#include <array>
#include <cstring>
#include "pico/stdlib.h"
#include "pico/time.h"
#include "pico/stdio_usb.h"
#include "hardware/uart.h"

#include "serial/cmd.hpp"
#include "serial/serial.hpp"

uart_inst_t* const UART_INST = uart0;
constexpr bool DEBUG_PRINT = false;

//------------------------------------------------------------------------------
// Core Definitions & Constants
//------------------------------------------------------------------------------
constexpr uint32_t FPGA_CLOCK_HZ = 48000000;    // FPGA clock frequency in Hz
constexpr uint32_t TICKS_TO_US = FPGA_CLOCK_HZ/1000000;

// UART configuration
constexpr uint32_t UART_BAUD_RATE = 230400;
constexpr uint8_t UART_TX_PIN = 0;
constexpr uint8_t UART_RX_PIN = 1;
constexpr uint8_t UART_FRAME_LENGTH = 12;      // Frame size in bytes (from FPGA): 12-byte raw metrics format

#define MODULE_NAME "LH"

//------------------------------------------------------------------------------
// Data Structures
//------------------------------------------------------------------------------

struct PulseProcessorFrame {
    uint8_t  sensor_id = 0;
    uint32_t raw_timestamp = 0;    // Raw 24-bit at 48MHz clock ticks from FPGA
    uint32_t Word = 0;             // 17-bit seed word (beam_word)
    uint32_t lfsr_loc = 0;         // LFSR Index (0-131071)
    uint8_t  poly_id = 0;          // 0-31
    uint8_t  basestation = 0;      // 0-15
    uint8_t  plane = 0;            // 0-1
    
    // Raw quality metrics 
    uint16_t metric_1 = 0;         // Error count of best polynomial (0-1023)
    uint16_t metric_2 = 0;         // Validation bits processed (0-2046)
    uint8_t  metric_3 = 0;         // Flag: Polynomial with most consecutive matches is different from polynomial with least amount of overall errors
    uint8_t  metric_4 = 0;      // Margin between 1st and 2nd best polynomial validation errors (0-127)
};

//------------------------------------------------------------------------------
// Utility Functions
//------------------------------------------------------------------------------
// 24 bit diffference
inline uint32_t TS_DIFF(uint32_t a, uint32_t b) { 
    return (a - b) & 0x00FFFFFF; 
}
// Handle wrap-around and check if difference is larger than limit
inline bool TS_ABS_DIFF_LARGER_THAN(uint32_t a, uint32_t b, uint32_t limit) {
    return TS_DIFF(a + limit, b) > (limit * 2);
}

//------------------------------------------------------------------------------
// Communication Layer
//------------------------------------------------------------------------------
void initCommunication() {
    stdio_init_all();
    uart_init(UART_INST, UART_BAUD_RATE);
    gpio_set_function(UART_TX_PIN, GPIO_FUNC_UART);
    gpio_set_function(UART_RX_PIN, GPIO_FUNC_UART);
}

//  12-Byte UART Packet (96 bits, 4x24-bit words)
//  Word layout (matches UARTPacker.sv):
// Word0 (24): [ metric_3(1) | SID(2) | metric_1(10) | metric_2(11) ]
// Word1 (24): [ 0(1) | nPoly(6) | Offset(17) ]
// Word2 (24): [ Timestamp(24) ]
// Word3 (24): [ metric_4(7) | BeamWord(17) ]
//  Bits in the words above are shown MSB-left (bit 23 on the left, bit 0 on the right).
//  On UART each 24-bit word is sent little-endian by byte:
//      byte 0 = bits [7:0], byte 1 = bits [15:8], byte 2 = bits [23:16].
//

uint8_t _determine_plane(uint32_t position) {
    uint32_t pi = 1 << 16; // 65536
    if (position > pi) {
        return 1;
    }
    return 0;
}

int parseFrame(PulseProcessorFrame &frame, const uint8_t *data) {  
    // Detect sync frame (all bytes = 0xFF)  
    bool isSyncFrame = true;  
    for (int i = 0; i < UART_FRAME_LENGTH; i++) { 
        if (data[i] != 0xFF) { 
            isSyncFrame = false; 
            break; 
        }  
    }  
    if (isSyncFrame) return -1;  

    // Word 0: [ metric_3(1) | SID(2) | metric_1(10) | metric_2(11) ]
    uint32_t word0 = data[0] | (data[1] << 8) | (data[2] << 16);
    frame.metric_2 = word0 & 0x7FF;            // bits 10:0
    frame.metric_1   = (word0 >> 11) & 0x3FF;    // bits 20:11
    frame.sensor_id   = (word0 >> 21) & 0x03;     // bits 22:21
    frame.metric_3    = (word0 >> 23) & 0x01;     // bit 23

    // Word 1: [ 0(1) | nPoly(6) | Offset(17) ]
    uint32_t word1 = data[3] | (data[4] << 8) | (data[5] << 16);
    frame.lfsr_loc    = word1 & 0x1FFFF;   // bits 16:0 (17 bits)
    frame.poly_id     = (word1 >> 17) & 0x3F;     // bits 22:17 (6 bits)
    frame.basestation = frame.poly_id >> 1;
    uint8_t channelFound = ((frame.poly_id >> 5) & 0x01) == 0;

    if ((word1 >> 23) & 0x01 || channelFound == 0) {
        return -2;
    }

    // Word 2: [ Timestamp(24) ]
    uint32_t word2 = data[6] | (data[7] << 8) | (data[8] << 16);
    frame.raw_timestamp = word2;

    // Word 3: [ metric_4(7) | BeamWord(17) ]
    uint32_t word3 = data[9] | (data[10] << 8) | (data[11] << 16);
    frame.Word         = word3 & 0x1FFFF;         // bits 16:0 (17 bits)
    frame.metric_4 = (word3 >> 17) & 0x7F;    // bits 23:17
    
    frame.plane = _determine_plane(frame.lfsr_loc);
    
    return 0;  
}

void identification_callback(const char *msg, uint32_t len) {
    id_callback(msg, MODULE_NAME);
}

void handle_serial_comm(SerialHandler *ser) {
    ser->handle_newline(identification_callback);
    ser->flush_queue();
}

//------------------------------------------------------------------------------
// Main Loop
//------------------------------------------------------------------------------
// Sync is not strictly required
int main() {
    initCommunication();
    SerialHandler ser_handler;
    
    uart_set_fifo_enabled(UART_INST, true);
    uart_set_hw_flow(UART_INST, false, false);

    while (!stdio_usb_connected()) { sleep_ms(100); }

    uint8_t buffer[UART_FRAME_LENGTH];
    uint8_t buffer_idx = 0;

    uint64_t total_ticks = 0;
    uint32_t last_ts_24 = 0;
    bool first_frame = true;
    
    // State Machine Flags
    bool is_aligned = false;
    int sync_bytes_seen = 0;

    while (true) {
        if (!DEBUG_PRINT) { handle_serial_comm(&ser_handler); }
        if (!is_aligned) {
            if (uart_is_readable(UART_INST)) {
                uint8_t b = uart_getc(UART_INST);
                if (b == 0xFF) {
                    sync_bytes_seen++;
                    if (sync_bytes_seen == UART_FRAME_LENGTH) {
                        is_aligned = true; 
                        if (DEBUG_PRINT) printf("SYNC ACQUIRED\n");
                        sync_bytes_seen = 0;
                    }
                } else {
                    sync_bytes_seen = 0; 
                }
            }
        } 
        else {
            uart_read_blocking(UART_INST, buffer, UART_FRAME_LENGTH);
            PulseProcessorFrame frame;
            int status = parseFrame(frame, buffer);

            if (status == 0) {
                if (first_frame) {
                    last_ts_24 = frame.raw_timestamp;
                    first_frame = false;
                }
                total_ticks += TS_DIFF(frame.raw_timestamp, last_ts_24);
                last_ts_24 = frame.raw_timestamp;
                uint64_t ts_us = total_ticks / TICKS_TO_US;

                if (DEBUG_PRINT) {
                    printf("{\"sensor_id\": %d, \"poly_id\": %d, \"lfsr_loc\": %lu, \"timestamp\": %lld, \"basestation\": %d, \"plane\": %d, \"metric_1\": %d, \"metric_2\": %d, \"metric_3\": %d, \"metric_4\": %d}\n",
                        frame.sensor_id, frame.poly_id, frame.lfsr_loc, (long long)ts_us, frame.basestation, frame.plane,
                        frame.metric_1, frame.metric_2, frame.metric_3, frame.metric_4);
                }
                else {
                    char response[MSG_BUF_SIZE];
                    snprintf(response, sizeof(response),
                        "{\"id\": %d, \"poly_id\": %d, \"lfsr_loc\": %lu, \"ts\": %lld, \"bs\": %d, \"plane\": %d, \"metric_1\": %d, \"metric_2\": %d}",
                        frame.sensor_id, frame.poly_id, frame.lfsr_loc, (long long)ts_us, frame.basestation, frame.plane,
                        frame.metric_1, frame.metric_2);
                    schedule_print(response);
                }
            }
            else if (status == -1) {
                // Sync frame detected, ignore
            }
            else if (status == -2) {
                is_aligned = false;
                sync_bytes_seen = 0;
            }
        }
    }
    return 0;
}
        
        