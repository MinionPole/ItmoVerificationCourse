`timescale 1ns/1ps

package codec_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // 1. Модель памяти таблиц (общая для encode и decode)
  class table_mem_model extends uvm_object;
    `uvm_object_utils(table_mem_model)
    logic [63:0] mem[logic [63:0]];
    int unsigned read_latency = 0; // Задержка ответа памяти (в тактах)

    function new(string name = "table_mem_model");
      super.new(name);
    endfunction

    function void write64(logic [63:0] addr, logic [63:0] data);
      mem[addr] = data;
    endfunction

    function logic [63:0] read64(logic [63:0] addr);
      if (mem.exists(addr)) return mem[addr];
      `uvm_warning("MEM_UNINIT", $sformatf("Read from uninitialized addr: 0x%016h", addr))
      return 64'd0;
    endfunction
  endclass

  // 2. Транзакция одного пакета (входной поток слов + конфиг + собранный выход)
  class codec_packet_item extends uvm_sequence_item;
    `uvm_object_utils(codec_packet_item)

    // Конфигурация пакета
    bit          encoding = 1'b1; // 1 = encode, 0 = decode
    logic [63:0] encode_table_base = 64'h1000;
    logic [63:0] decode_table_base = 64'h2000;
    logic [63:0] table_idx_base    = 64'd0;

    // Входные слова (beats)
    logic [63:0] req_data[$];
    logic [6:0]  req_bcnt[$];
    logic [63:0] req_cnt[$];

    // Задержки для проверки backpressure
    int unsigned res_ready_delay = 0;

    // Выходные слова (заполняются драйвером/монитором)
    logic [63:0] res_data[$];
    logic [6:0]  res_bcnt[$];
    logic [63:0] res_cnt[$];

    function new(string name = "codec_packet_item");
      super.new(name);
    endfunction

    function string convert2string();
      return $sformatf("enc=%0b root=%0d req_beats=%0d res_beats=%0d",
                       encoding, table_idx_base, req_data.size(), res_data.size());
    endfunction
  endclass

  // 3. Sequencer
  typedef uvm_sequencer #(codec_packet_item) codec_sequencer;

  // 4. Driver (управляет потоками io_req, io_res и обслуживает память)
  class codec_driver extends uvm_driver #(codec_packet_item);
    `uvm_component_utils(codec_driver)
    virtual codec_if vif;
    table_mem_model mem_model;

    function new(string name = "codec_driver", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual codec_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "Virtual interface not found")
      if (!uvm_config_db#(table_mem_model)::get(this, "", "mem_model", mem_model))
        `uvm_fatal("NOMEM", "Memory model not found")
    endfunction

    task run_phase(uvm_phase phase);
      vif.io_req_valid <= 0;
      vif.io_req_bits_data <= 0;
      vif.io_req_bits_bcnt <= 0;
      vif.io_req_bits_cnt  <= 0;
      vif.io_req_bits_last <= 0;
      vif.io_res_ready <= 0;
      vif.io_encodeMem_ready <= 0;
      vif.io_encodeMem_rdata <= 0;
      vif.io_decodeMem_ready <= 0;
      vif.io_decodeMem_rdata <= 0;
      vif.io_config_encoding <= 0;
      vif.io_config_encodeTableBase <= 0;
      vif.io_config_decodeTableBase <= 0;
      vif.io_config_tableIdxBase <= 0;

      // Ждем снятия reset
      @(negedge vif.reset);
      repeat (2) @(posedge vif.clock);
      `uvm_info("DRV", "Reset released, starting driver", UVM_LOW)

      fork
        service_encode_mem();
        service_decode_mem();
      join_none

      forever begin
        codec_packet_item item;
        `uvm_info("DRV", "Waiting for item from sequencer...", UVM_LOW)
        seq_item_port.get_next_item(item);
        `uvm_info("DRV", $sformatf("Got item, busy=%0b", vif.io_config_busy), UVM_LOW)
        drive_packet(item);
        seq_item_port.item_done();
      end
    endtask

    task service_encode_mem();
      forever begin
        @(posedge vif.clock);
        if (!vif.reset && vif.io_encodeMem_valid && !vif.io_encodeMem_ready) begin
          repeat (mem_model.read_latency) @(posedge vif.clock);
          @(negedge vif.clock);
          vif.io_encodeMem_rdata <= mem_model.read64(vif.io_encodeMem_addr);
          vif.io_encodeMem_ready <= 1'b1;
          `uvm_info("ENC_MEM", $sformatf("addr=0x%0h (sym='%c') -> rdata=0x%016h",
                    vif.io_encodeMem_addr, 8'((vif.io_encodeMem_addr - 64'h1000) >> 3),
                    mem_model.read64(vif.io_encodeMem_addr)), UVM_LOW)
          @(posedge vif.clock);
          @(negedge vif.clock);
          vif.io_encodeMem_ready <= 1'b0;
        end
      end
    endtask

    task service_decode_mem();
      forever begin
        @(posedge vif.clock);
        if (!vif.reset && vif.io_decodeMem_valid && !vif.io_decodeMem_ready) begin
          repeat (mem_model.read_latency) @(posedge vif.clock);
          @(negedge vif.clock);
          vif.io_decodeMem_rdata <= mem_model.read64(vif.io_decodeMem_addr);
          vif.io_decodeMem_ready <= 1'b1;
          `uvm_info("DEC_MEM", $sformatf("node=%0d (addr=0x%0h) -> rdata=0x%016h",
                    (vif.io_decodeMem_addr - 64'h2000) >> 3,
                    vif.io_decodeMem_addr,
                    mem_model.read64(vif.io_decodeMem_addr)), UVM_LOW)
          @(posedge vif.clock);
          @(negedge vif.clock);
          vif.io_decodeMem_ready <= 1'b0;
        end
      end
    endtask

    task drive_packet(codec_packet_item item);
      //while (vif.io_config_busy) @(posedge vif.clock);
      if (vif.io_config_busy)
        `uvm_warning("DRV_BUSY", "io_config_busy is 1 before packet start!")

      @(negedge vif.clock);
      vif.io_config_encoding        <= item.encoding;
      vif.io_config_encodeTableBase <= item.encode_table_base;
      vif.io_config_decodeTableBase <= item.decode_table_base;
      vif.io_config_tableIdxBase    <= item.table_idx_base;
      @(posedge vif.clock);
      `uvm_info("DRV", $sformatf("Start packet enc=%0b", item.encoding), UVM_LOW)

      fork
        begin : send_req
          for (int i = 0; i < item.req_data.size(); i++) begin
            @(negedge vif.clock);
            vif.io_req_valid     <= 1'b1;
            vif.io_req_bits_data <= item.req_data[i];
            vif.io_req_bits_bcnt <= item.req_bcnt[i];
            vif.io_req_bits_cnt  <= item.req_cnt[i];
            vif.io_req_bits_last <= (i == item.req_data.size() - 1);
            do @(posedge vif.clock); while (!vif.io_req_ready);
            `uvm_info("DRV", $sformatf("Sent req beat %0d", i), UVM_LOW)
          end
          @(negedge vif.clock);
          vif.io_req_valid <= 1'b0;
          vif.io_req_bits_last <= 1'b0;
        end

        begin : recv_res
          bit got_last = 0;
          while (!got_last) begin
            @(negedge vif.clock);
            if (item.res_ready_delay > 0) begin
              vif.io_res_ready <= 1'b0;
              repeat (item.res_ready_delay) @(negedge vif.clock);
            end
            vif.io_res_ready <= 1'b1;
            @(posedge vif.clock);
            if (vif.io_res_valid && vif.io_res_ready) begin
              item.res_data.push_back(vif.io_res_bits_data);
              item.res_bcnt.push_back(vif.io_res_bits_bcnt);
              item.res_cnt.push_back(vif.io_res_bits_cnt);
              got_last = vif.io_res_bits_last;
              `uvm_info("DRV", $sformatf("Got res beat data=0x%016h last=%0b", vif.io_res_bits_data, got_last), UVM_LOW)
            end
          end
          @(negedge vif.clock);
          vif.io_res_ready <= 1'b0;
        end
      join
    endtask
  endclass
  // 5. Monitor (наблюдает за выходом и передает в scoreboard)

  // 6. Agent
  class codec_agent extends uvm_agent;
    `uvm_component_utils(codec_agent)
    codec_sequencer seqr;
    codec_driver    drv;

    function new(string name = "codec_agent", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      seqr = codec_sequencer::type_id::create("seqr", this);
      drv  = codec_driver::type_id::create("drv", this);
      //mon  = codec_monitor::type_id::create("mon", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);
      drv.seq_item_port.connect(seqr.seq_item_export);
    endfunction
  endclass

  // 7. Environment
  class codec_env extends uvm_env;
    `uvm_component_utils(codec_env)
    codec_agent agent;

    function new(string name = "codec_env", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      agent = codec_agent::type_id::create("agent", this);
    endfunction
  endclass

`include "codec_tests.svh"

endpackage