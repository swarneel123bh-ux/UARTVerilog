`timescale 1ns/1ps
module uart_tb();
  reg        master_clk;
  reg        master_rstb;
  reg        tx_valid;
  reg  [7:0] tx_data;
  wire [7:0] rx_data;
  wire       serial_data;
  wire       tx_ready;
  wire       rx_data_valid;
  wire       rx_frame_error;

  localparam CLK_FREQ  = 50_000_000;
  localparam BAUD_RATE = 9600;
  localparam CLK_PERIOD = 1_000_000_000 / CLK_FREQ;  // 20 ns

  uart_tx #(CLK_FREQ, BAUD_RATE) tx (
    master_clk,
    master_rstb,
    tx_data,
    tx_valid,
    tx_ready,
    serial_data
  );

  uart_rx #(CLK_FREQ, BAUD_RATE) rx (
    master_clk,
    master_rstb,
    serial_data,
    rx_data,
    rx_data_valid,
    rx_frame_error
  );

  initial master_clk = 0;
  always #(CLK_PERIOD/2) master_clk = ~master_clk;

  task send_byte;
    input [7:0] data;
    begin
      @(posedge master_clk);
      tx_data  <= data;
      tx_valid <= 1;
      @(posedge master_clk);
      tx_valid <= 0;
      @(negedge tx_ready);
      @(posedge tx_ready);
    end
  endtask

  task check_rx;
    input [7:0] expected;
    begin
      @(posedge rx_data_valid);
      if (rx_data === expected)
        $display("[%0t] PASS: expected 0x%02X  got 0x%02X", $time, expected, rx_data);
      else
        $display("[%0t] FAIL: expected 0x%02X  got 0x%02X", $time, expected, rx_data);
      if (rx_frame_error)
        $display("[%0t] WARNING: frame_error asserted", $time);
    end
  endtask

  initial begin
    $dumpfile("build/vcd/uart_tb.vcd");
    $dumpvars(0, uart_tb);
    $timeformat(-6, 3, " us", 10);

    master_rstb = 1'b0;
    tx_valid    = 1'b0;
    tx_data     = 8'h00;
    repeat(5) @(posedge master_clk);
    master_rstb = 1'b1;
    repeat(2) @(posedge master_clk);

    $display("--- 0x55 ---");
    fork
      send_byte(8'h55);
      check_rx(8'h55);
    join

    $display("--- 0xAA ---");
    fork
      send_byte(8'hAA);
      check_rx(8'hAA);
    join

    $display("--- 0xFF ---");
    fork
      send_byte(8'hFF);
      check_rx(8'hFF);
    join

    $display("--- 0x00 ---");
    fork
      send_byte(8'h00);
      check_rx(8'h00);
    join

    $display("--- back-to-back 0x12 0x34 ---");
    fork
      begin send_byte(8'h12); send_byte(8'h34); end
      begin check_rx(8'h12);  check_rx(8'h34);  end
    join

    $display("--- done ---");
    repeat(100) @(posedge master_clk);
    $finish;
  end

  initial begin
    #50_000_000;
    $display("TIMEOUT — simulation hung");
    $finish;
  end

endmodule
