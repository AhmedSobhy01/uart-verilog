module uart_top #(parameter clk_freq = 1000000, parameter baud_rate = 9600) (
  input clk,
  input rst,
  input rx,
  input [7:0] tx_in,
  input new_data,
  output tx,
  output done_tx,
  output [7:0] rx_out,
  output done_rx
);
  uart_tx #(clk_freq, baud_rate) utx(clk, rst, new_data, tx_in, tx, done_tx);
  uart_rx #(clk_freq, baud_rate) urx(clk, rst, rx, rx_out, done_rx, );
endmodule