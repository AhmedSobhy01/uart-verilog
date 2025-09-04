`timescale 1us/1ns

module uart_rx_tb;
  reg clk = 0;
  reg rst = 1;
  reg rx;
  wire [7:0] rx_data;
  wire done_rx;

  reg [7:0] data = 8'hA5;

  always #0.5 clk = ~clk;

  uart_rx #(.clk_freq(1000000), .baud_rate(1000000 / 2)) urx (rx_data, done_rx, clk, rst, rx);

  integer i;

  initial
  begin
    #2 rst = 0;

    #2 rx = 0;
    #4;
    for (i = 0; i < 8; i = i + 1)
    begin
      rx = data[i];
      #4;
    end
    rx = 1;

    wait (done_rx == 1);

    if (data == rx_data)
      $display("Success: received %h", rx_data);
    else
      $display("Fail: received %h", rx_data);
  end
endmodule
