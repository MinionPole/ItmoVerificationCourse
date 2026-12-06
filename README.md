# Функциональная верификация RTL-модуля `Codec` (UVM + Verilator)

**Автор:** Юнусов Роман Ильдарович, группа P4219  
**Вариант:** Лабораторная работа №1, модуль `Codec` (`rtl/Codec.sv`, SHA-256: `a923a99b353d981e93cc470bf655b8a1c58b8e279500d08c3e60d2eb5811c986`)  
**Инструменты:** Verilator 5.052, Accellera UVM 2020.3.1 (`+define+UVM_NO_DPI`), GTKWave

## Структура репозитория

- `rtl/Codec.sv` — проверяемый RTL-модуль аппаратного кодека Хаффмана (`HuffmanEncoder`, `HuffmanDecoder`, `StreamReducer`, `Codec`).
- `codec_if.sv` — интерфейс SystemVerilog для подключения портов DUT к UVM-окружению.
- `codec_pkg.sv` — основные компоненты UVM-стенда (`table_mem_model`, `codec_packet_item`, `codec_driver`, `codec_agent`, `codec_env`).
- `codec_tests.svh` — базовый класс `codec_base_test` и изолированные тесты (`abacaba_test`, `bug1_test`–`bug4_test`).
- `uvm_tb.sv` — верхний модуль симуляции (генерация `clock`/`reset`, запись волн в `uvm_codec.vcd`, запуск UVM).
- `docs/` — отчёты по найденным дефектам (`report-bug1..4*.md`) и скриншоты осциллограмм (`rep_images/`).

## Запуск тестов

Перед запуском убедитесь, что окружение Verilator и UVM развёрнуто (`python3 scripts/bootstrap.py`).

```bash
# Базовый прогон на контрольном примере "abacabad" из спецификации
make uvm UVM_TEST=abacaba_test UVM_FILES='rtl/Codec.sv codec_if.sv codec_pkg.sv uvm_tb.sv'

# Воспроизведение выявленных дефектов (ожидается UVM_ERROR и exit code = 1):
make uvm UVM_TEST=bug1_test SEED=2026 UVM_FILES='rtl/Codec.sv codec_if.sv codec_pkg.sv uvm_tb.sv'
make uvm UVM_TEST=bug2_test SEED=2026 UVM_FILES='rtl/Codec.sv codec_if.sv codec_pkg.sv uvm_tb.sv'
make uvm UVM_TEST=bug3_test SEED=2026 UVM_FILES='rtl/Codec.sv codec_if.sv codec_pkg.sv uvm_tb.sv'
make uvm UVM_TEST=bug4_test SEED=2026 UVM_FILES='rtl/Codec.sv codec_if.sv codec_pkg.sv uvm_tb.sv'
```

## Сводка найденных дефектов

| ID | Модуль / строка RTL | Краткое описание | Тест |
|---|---|---|---|
| `BUG-01` | `HuffmanEncoder`, стр. 102 | Инверсия младшего бита кодового слова при кодировании символа `0x61` (`'a'`) | `bug1_test` |
| `BUG-02` | `Codec`, стр. 445 | Завышение на +1 счётчика валидных байт (`io_res_bits_cnt`) на выходе модуля | `bug2_test` |
| `BUG-03` | `HuffmanDecoder`, стр. 229 | Искажение байта `0x63` (`'c'`) в `0x62` (`'b'`) при декодировании | `bug3_test` |
| `BUG-04` | `Codec`, стр. 452–453 | Полная инверсия логического уровня выходного флага занятости `io_config_busy` | `bug4_test` |
