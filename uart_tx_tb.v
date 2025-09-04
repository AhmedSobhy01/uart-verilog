`timescale 1us/1ns

module uart_tx_tb;
  reg clk = 0;
  reg rst = 1;
  reg [7:0] tx_data = 8'hA5;
  reg new_data = 0;
  wire tx;
  wire done_tx;

  always #0.5 clk = ~clk;

  uart_tx #(.clk_freq(1000000), .baud_rate(1000000 / 2)) utx (tx, done_tx, clk, rst, new_data, tx_data);

  reg [7:0] received_data;
  integer i;

  initial
  begin
    #2 rst = 0;

    #2 new_data = 1;
    #2 new_data = 0;

    wait (tx == 0);

    #4;

    for (i = 0; i < 8; i = i + 1)
    begin
      received_data[i] = tx;
      #4;
    end

    wait (done_tx == 1);

    if (tx_data == received_data)
      $display("Success: received %h", received_data);
    else
      $display("Fail: received %h", received_data);
  end
endmodule
