module uart_top #(parameter clk_freq = 1000000, parameter baud_rate = 9600) (
  output tx,
  output done_tx,
  output [7:0] rx_out,
  output done_rx,
  input clk,
  input rst,
  input rx,
  input [7:0] tx_in,
  input new_data
);
  uart_tx #(clk_freq, baud_rate) utx(tx, done_tx, clk, rst, new_data, tx_in);
  uart_rx #(clk_freq, baud_rate) urx(rx_out, done_rx, clk, rst, rx);
endmodule