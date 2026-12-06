`timescale 1ns/1ps

interface codec_if(input logic clock, input logic reset);
  // Request stream (to DUT)
  logic        io_req_ready;
  logic        io_req_valid;
  logic [63:0] io_req_bits_data;
  logic [6:0]  io_req_bits_bcnt;
  logic [63:0] io_req_bits_cnt;
  logic        io_req_bits_last;

  // Response stream (from DUT)
  logic        io_res_ready;
  logic        io_res_valid;
  logic [63:0] io_res_bits_data;
  logic [6:0]  io_res_bits_bcnt;
  logic [63:0] io_res_bits_cnt;
  logic        io_res_bits_last;

  // Encode memory port
  logic [63:0] io_encodeMem_addr;
  logic        io_encodeMem_valid;
  logic        io_encodeMem_ready;
  logic        io_encodeMem_mode;
  logic [63:0] io_encodeMem_wdata;
  logic [63:0] io_encodeMem_rdata;

  // Decode memory port
  logic [63:0] io_decodeMem_addr;
  logic        io_decodeMem_valid;
  logic        io_decodeMem_ready;
  logic        io_decodeMem_mode;
  logic [63:0] io_decodeMem_wdata;
  logic [63:0] io_decodeMem_rdata;

  // Configuration
  logic [63:0] io_config_encodeTableBase;
  logic [63:0] io_config_decodeTableBase;
  logic [63:0] io_config_tableIdxBase;
  logic        io_config_encoding;
  logic        io_config_busy;

endinterface