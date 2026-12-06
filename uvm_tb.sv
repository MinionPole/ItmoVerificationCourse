`timescale 1ns/1ps
import uvm_pkg::*;
`include "uvm_macros.svh"
import codec_pkg::*;

module uvm_tb;
  logic clock = 0;
  always #5 clock = ~clock;
  logic reset = 1;

  codec_if vif(clock, reset);

  Codec dut (
    .clock(clock),
    .reset(reset),
    .io_req_ready(vif.io_req_ready),
    .io_req_valid(vif.io_req_valid),
    .io_req_bits_data(vif.io_req_bits_data),
    .io_req_bits_bcnt(vif.io_req_bits_bcnt),
    .io_req_bits_cnt(vif.io_req_bits_cnt),
    .io_req_bits_last(vif.io_req_bits_last),
    .io_res_ready(vif.io_res_ready),
    .io_res_valid(vif.io_res_valid),
    .io_res_bits_data(vif.io_res_bits_data),
    .io_res_bits_bcnt(vif.io_res_bits_bcnt),
    .io_res_bits_cnt(vif.io_res_bits_cnt),
    .io_res_bits_last(vif.io_res_bits_last),
    .io_encodeMem_addr(vif.io_encodeMem_addr),
    .io_encodeMem_valid(vif.io_encodeMem_valid),
    .io_encodeMem_ready(vif.io_encodeMem_ready),
    .io_encodeMem_mode(vif.io_encodeMem_mode),
    .io_encodeMem_wdata(vif.io_encodeMem_wdata),
    .io_encodeMem_rdata(vif.io_encodeMem_rdata),
    .io_decodeMem_addr(vif.io_decodeMem_addr),
    .io_decodeMem_valid(vif.io_decodeMem_valid),
    .io_decodeMem_ready(vif.io_decodeMem_ready),
    .io_decodeMem_mode(vif.io_decodeMem_mode),
    .io_decodeMem_wdata(vif.io_decodeMem_wdata),
    .io_decodeMem_rdata(vif.io_decodeMem_rdata),
    .io_config_encodeTableBase(vif.io_config_encodeTableBase),
    .io_config_decodeTableBase(vif.io_config_decodeTableBase),
    .io_config_tableIdxBase(vif.io_config_tableIdxBase),
    .io_config_encoding(vif.io_config_encoding),
    .io_config_busy(vif.io_config_busy)
  );

  initial begin
    $dumpfile("uvm_codec.vcd");
    $dumpvars(0, uvm_tb);
    uvm_config_db#(virtual codec_if)::set(null, "*", "vif", vif);
    run_test("codec_base_test");
  end

  initial begin
    repeat (4) @(negedge clock);
    reset = 0;
  end

  initial begin
    #100000;
    `uvm_fatal("TIMEOUT", "Simulation timed out")
  end
endmodule