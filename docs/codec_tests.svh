  // секуенсы
  // 8. Тестовая последовательность на примере "abacabad" из спецификации
  class abacabad_seq extends uvm_sequence #(codec_packet_item);
    `uvm_object_utils(abacabad_seq)
    table_mem_model mem_model;

    function new(string name = "abacabad_seq");
      super.new(name);
    endfunction

    task body();
      codec_packet_item enc_item, dec_item;

      // Заполняем таблицу кодирования (base = 0x1000) для 'a'(97), 'b'(98), 'c'(99), 'd'(100)
      mem_model.write64(64'h1000 + 8*97,  64'h0400000000000000); // a: len=1, code=0
      mem_model.write64(64'h1000 + 8*98,  64'h0800000000000002); // b: len=2, code=10
      mem_model.write64(64'h1000 + 8*99,  64'h0c00000000000006); // c: len=3, code=110
      mem_model.write64(64'h1000 + 8*100, 64'h0c00000000000007); // d: len=3, code=111

      // Заполняем таблицу декодирования (base = 0x2000, root = 258)
            // Заполняем таблицу декодирования (base = 0x2000, root = 258)
      mem_model.write64(64'h2000 + 8*97,  64'h00000000ffff0061); // лист 'a'
      mem_model.write64(64'h2000 + 8*98,  64'h00000000ffff0062); // лист 'b'
      mem_model.write64(64'h2000 + 8*99,  64'h00000000ffff0063); // лист 'c'
      mem_model.write64(64'h2000 + 8*100, 64'h00000000ffff0064); // лист 'd'
      mem_model.write64(64'h2000 + 8*256, 64'h0000000000630064); // 256 -> (c, d)
      mem_model.write64(64'h2000 + 8*257, 64'h0000000000620100); // 257 -> (b, 256)
      mem_model.write64(64'h2000 + 8*258, 64'h0000000000610101); // 258 -> (a, 257)

      // 1) Encode "abacabad" -> ожидаем 0x4c9c000000000000, bcnt=13, cnt=2
      enc_item = codec_packet_item::type_id::create("enc_item");
      enc_item.encoding = 1'b1;
      enc_item.encode_table_base = 64'h1000;
      enc_item.req_data.push_back(64'h6162616361626164); // "abacabad"
      enc_item.req_bcnt.push_back(7'd63);
      enc_item.req_cnt.push_back(64'd8);
      start_item(enc_item);
      finish_item(enc_item);

      `uvm_info("TEST_ENC", $sformatf("Encoded: data=0x%016h (exp 0x4c9c000000000000), bcnt=%0d (exp 13), cnt=%0d (exp 2)",
                enc_item.res_data, enc_item.res_bcnt, enc_item.res_cnt), UVM_LOW)

      // 2) Decode 0x4c9c000000000000 -> ожидаем "abacabad" (0x6162616361626164), bcnt=63, cnt=8
      dec_item = codec_packet_item::type_id::create("dec_item");
      dec_item.encoding = 1'b0;
      dec_item.decode_table_base = 64'h2000;
      dec_item.table_idx_base    = 64'd258;
      dec_item.req_data.push_back(64'h4c9c000000000000);
      dec_item.req_bcnt.push_back(7'd13);
      dec_item.req_cnt.push_back(64'd2);
      start_item(dec_item);
      finish_item(dec_item);

      `uvm_info("TEST_DEC", $sformatf("Decoded: data=0x%016h (exp 0x6162616361626164), bcnt=%0d (exp 63), cnt=%0d (exp 8)",
                dec_item.res_data, dec_item.res_bcnt, dec_item.res_cnt), UVM_LOW)
    endtask
  endclass

  class bug1_seq extends uvm_sequence #(codec_packet_item);
    `uvm_object_utils(bug1_seq)
    table_mem_model mem_model;

    function new(string name = "bug1_seq");
      super.new(name);
    endfunction

    task send_one_char(byte sym, logic [5:0] len, logic [57:0] code, string tag);
      codec_packet_item item = codec_packet_item::type_id::create("item");
      logic [63:0] exp_data = {code, 6'd0} << (58 - len);
      logic [6:0]  exp_bcnt = len - 7'd1;

      mem_model.write64(64'h1000 + 8*sym, {len, code});
      item.encoding = 1'b1;
      item.encode_table_base = 64'h1000;
      item.req_data.push_back({sym, 56'd0});
      item.req_bcnt.push_back(7'd7);
      item.req_cnt.push_back(64'd1);
      start_item(item);
      finish_item(item);

      if (item.res_data[0] != exp_data || item.res_bcnt[0] != exp_bcnt)
        `uvm_error(tag, $sformatf("FAIL char='%c' (0x%02h) len=%0d: got data=0x%016h bcnt=%0d, exp data=0x%016h bcnt=%0d",
                   sym, sym, len, item.res_data[0], item.res_bcnt[0], exp_data, exp_bcnt))
      else
        `uvm_info(tag, $sformatf("PASS char='%c' (0x%02h) len=%0d -> data=0x%016h bcnt=%0d",
                  sym, sym, len, item.res_data[0], item.res_bcnt[0]), UVM_LOW)
    endtask

    task body();
      byte word[7] = '{"a", "b", "a", "c", "a", "b", "a"};

      // 1. Посимвольно кодируем "abacaba" (a=0, b=10, c=110)
      foreach (word[i]) begin
        case (word[i])
          "a": send_one_char("a", 6'd1, 58'b0,   "STEP1_ABACABA");
          "b": send_one_char("b", 6'd2, 58'b10,  "STEP1_ABACABA");
          "c": send_one_char("c", 6'd3, 58'b110, "STEP1_ABACABA");
        endcase
      end

      // 2. Изолируем условие длины: проверяем 'a' с кодом длиной 2 бита (00 и 10)
      send_one_char("a", 6'd2, 58'b00, "STEP2_A_LEN2_00");
      send_one_char("a", 6'd2, 58'b10, "STEP2_A_LEN2_10");
    endtask
  endclass

  class bug2_seq extends uvm_sequence #(codec_packet_item);
    `uvm_object_utils(bug2_seq)
    table_mem_model mem_model;

    function new(string name = "bug2_seq");
      super.new(name);
    endfunction

    task check_cnt(logic [5:0] len, logic [63:0] exp_cnt, string tag);
      codec_packet_item item = codec_packet_item::type_id::create("item");
      mem_model.write64(64'h1000 + 8*8'h62, {len, 58'd0});
      item.encoding = 1'b1;
      item.encode_table_base = 64'h1000;
      item.req_data.push_back({8'h62, 56'd0});
      item.req_bcnt.push_back(7'd7);
      item.req_cnt.push_back(64'd1);
      start_item(item);
      finish_item(item);

      if (item.res_cnt[0] != exp_cnt)
        `uvm_error(tag, $sformatf("FAIL len=%0d (bcnt=%0d): got cnt=%0d, exp cnt=%0d",
                   len, item.res_bcnt[0], item.res_cnt[0], exp_cnt))
      else
        `uvm_info(tag, $sformatf("PASS len=%0d -> cnt=%0d", len, item.res_cnt[0]), UVM_LOW)
    endtask

    task body();
      check_cnt(6'd1, 64'd1, "BUG2_CNT_1BIT");
      check_cnt(6'd8, 64'd1, "BUG2_CNT_8BIT");
      check_cnt(6'd9, 64'd2, "BUG2_CNT_9BIT");
    endtask
  endclass

  class bug3_seq extends uvm_sequence #(codec_packet_item);
    `uvm_object_utils(bug3_seq)
    table_mem_model mem_model;

    function new(string name = "bug3_seq");
      super.new(name);
    endfunction

    task decode_one(logic [63:0] in_bits, logic [6:0] in_bcnt, logic [63:0] in_cnt, byte exp_char, string tag);
      codec_packet_item item = codec_packet_item::type_id::create("item");
      logic [63:0] exp_data = {exp_char, 56'd0};

      item.encoding          = 1'b0; // режим декодирования
      item.decode_table_base = 64'h2000;
      item.table_idx_base    = 64'd258; // корень дерева
      item.req_data.push_back(in_bits);
      item.req_bcnt.push_back(in_bcnt);
      item.req_cnt.push_back(in_cnt);
      start_item(item);
      finish_item(item);

      if (item.res_data[0] != exp_data || item.res_bcnt[0] != 7'd7)
        `uvm_error(tag, $sformatf("FAIL exp='%c' (0x%02h): got data=0x%016h bcnt=%0d, exp data=0x%016h bcnt=7",
                   exp_char, exp_char, item.res_data[0], item.res_bcnt[0], exp_data))
      else
        `uvm_info(tag, $sformatf("PASS decoded '%c' (0x%02h) -> data=0x%016h bcnt=%0d",
                  exp_char, exp_char, item.res_data[0], item.res_bcnt[0]), UVM_LOW)
    endtask

    task body();
      // Заполняем дерево декодирования (base = 0x2000, root = 258)
      mem_model.write64(64'h2000 + 8*97,  64'h00000000ffff0061); // лист 'a'
      mem_model.write64(64'h2000 + 8*98,  64'h00000000ffff0062); // лист 'b'
      mem_model.write64(64'h2000 + 8*99,  64'h00000000ffff0063); // лист 'c'
      mem_model.write64(64'h2000 + 8*100, 64'h00000000ffff0064); // лист 'd'
      mem_model.write64(64'h2000 + 8*256, 64'h0000000000630064); // 256 -> (0:'c', 1:'d')
      mem_model.write64(64'h2000 + 8*257, 64'h0000000000620100); // 257 -> (0:'b', 1:256)
      mem_model.write64(64'h2000 + 8*258, 64'h0000000000610101); // 258 -> (0:'a', 1:257)

      // Декодируем каждый символ по отдельности:
      decode_one(64'h0000000000000000, 7'd0, 64'd1, "a", "DEC_CHAR_A_0");   // код 0 (1 бит) -> 'a'
      decode_one(64'h8000000000000000, 7'd1, 64'd1, "b", "DEC_CHAR_B_10");  // код 10 (2 бита) -> 'b'
      decode_one(64'hc000000000000000, 7'd2, 64'd1, "c", "DEC_CHAR_C_110"); // код 110 (3 бита) -> 'c'
      decode_one(64'he000000000000000, 7'd2, 64'd1, "d", "DEC_CHAR_D_111"); // код 111 (3 бита) -> 'd'

      mem_model.write64(64'h2000 + 8*99, 64'h00000000ffff0065);
      decode_one(64'hc000000000000000, 7'd2, 64'd1, "e", "DEC_CTRL_E_110");
      mem_model.write64(64'h2000 + 8*97, 64'h00000000ffff0063);
      decode_one(64'h0000000000000000, 7'd0, 64'd1, "c", "DEC_CTRL_C_0");
    endtask
  endclass

  class bug4_seq extends uvm_sequence #(codec_packet_item);
    `uvm_object_utils(bug4_seq)
    table_mem_model mem_model;
    virtual codec_if vif;

    function new(string name = "bug4_seq");
      super.new(name);
    endfunction

    task body();
      codec_packet_item item = codec_packet_item::type_id::create("item");

      // 1. Проверка в состоянии покоя (IDLE после сброса)
      wait (vif.reset === 1'b0); @(posedge vif.clock);
      if (vif.io_config_busy !== 1'b0)
        `uvm_error("BUG4_BUSY_IDLE", $sformatf("FAIL in IDLE before packet: got io_config_busy=%0b, exp 0", vif.io_config_busy))
      else
        `uvm_info("BUG4_BUSY_IDLE", "PASS in IDLE: io_config_busy=0", UVM_LOW)

      // Запускаем обычный пакет кодирования символа 'b'
      mem_model.write64(64'h1000 + 8*8'h62, {6'd2, 58'b10});
      item.encoding = 1'b1;
      item.encode_table_base = 64'h1000;
      item.req_data.push_back({8'h62, 56'd0});
      item.req_bcnt.push_back(7'd7);
      item.req_cnt.push_back(64'd1);

      fork
        begin
          start_item(item);
          finish_item(item);
        end
        begin
          // Ждём активной фазы обработки (запрос в память внутри пакета)
          wait (vif.io_encodeMem_valid == 1'b1);
          @(posedge vif.clock);
          if (vif.io_config_busy !== 1'b1)
            `uvm_error("BUG4_BUSY_ACTIVE", $sformatf("FAIL during active packet: got io_config_busy=%0b, exp 1", vif.io_config_busy))
          else
            `uvm_info("BUG4_BUSY_ACTIVE", "PASS during active packet: io_config_busy=1", UVM_LOW)
        end
      join

      // 3. Проверка после завершения пакета
      repeat (2) @(posedge vif.clock);
      if (vif.io_config_busy !== 1'b0)
        `uvm_error("BUG4_BUSY_AFTER", $sformatf("FAIL in IDLE after packet: got io_config_busy=%0b, exp 0", vif.io_config_busy))
      else
        `uvm_info("BUG4_BUSY_AFTER", "PASS after packet: io_config_busy=0", UVM_LOW)
    endtask
  endclass



  // тесты
  class codec_base_test extends uvm_test;
    `uvm_component_utils(codec_base_test)
    codec_env env;
    table_mem_model mem_model;

    function new(string name = "codec_base_test", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = codec_env::type_id::create("env", this);
      mem_model = table_mem_model::type_id::create("mem_model");
      uvm_config_db#(table_mem_model)::set(this, "env.agent.drv", "mem_model", mem_model);
    endfunction
  endclass

  class bug1_test extends codec_base_test;
    `uvm_component_utils(bug1_test)
    function new(string name = "bug1_test", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      bug1_seq seq;
      phase.raise_objection(this);
      seq = bug1_seq::type_id::create("seq");
      seq.mem_model = mem_model;
      seq.start(env.agent.seqr);
      #100;
      phase.drop_objection(this);
    endtask
  endclass

  class abacaba_test extends codec_base_test;
    `uvm_component_utils(abacaba_test)
    function new(string name = "abacaba_test", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      abacabad_seq seq;
      phase.raise_objection(this);
      seq = abacabad_seq::type_id::create("seq");
      seq.mem_model = mem_model;
      seq.start(env.agent.seqr);
      #100;
      phase.drop_objection(this);
    endtask
  endclass

  class bug2_test extends codec_base_test;
    `uvm_component_utils(bug2_test)
    function new(string name = "bug2_test", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      bug2_seq seq;
      phase.raise_objection(this);
      seq = bug2_seq::type_id::create("seq");
      seq.mem_model = mem_model;
      seq.start(env.agent.seqr);
      #100;
      phase.drop_objection(this);
    endtask
  endclass

  class bug3_test extends codec_base_test;
    `uvm_component_utils(bug3_test)
    function new(string name = "bug3_test", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      bug3_seq seq;
      phase.raise_objection(this);
      seq = bug3_seq::type_id::create("seq");
      seq.mem_model = mem_model;
      seq.start(env.agent.seqr);
      #100;
      phase.drop_objection(this);
    endtask
  endclass

  class bug4_test extends codec_base_test;
    `uvm_component_utils(bug4_test)
    function new(string name = "bug4_test", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      bug4_seq seq;
      phase.raise_objection(this);
      seq = bug4_seq::type_id::create("seq");
      seq.mem_model = mem_model;
      seq.vif = env.agent.drv.vif;
      seq.start(env.agent.seqr);
      #100;
      phase.drop_objection(this);
    endtask
  endclass