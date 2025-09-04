module uart_tx #(parameter clk_freq = 1000000, parameter baud_rate = 9600) (
  output reg tx,
  output reg done,
  input clk,
  input rst,
  input new_data,
  input [7:0] tx_data
);
  // Generate baud rate clock
  localparam clk_count = clk_freq / baud_rate;

  reg u_clk = 0;
  reg [31:0] clk_divider_count = 0;

  always @(posedge clk)
  begin
    if (clk_divider_count < clk_count / 2)
      clk_divider_count <= clk_divider_count + 1;
    else
    begin
      clk_divider_count <= 0;
      u_clk <= ~u_clk;
    end
  end

  // FSM: 00 Idle, 01 Start Bit, 10 Transfer, 11 Done
  reg [3:0] counts = 0;
  reg [1:0] state = 2'b00;
  reg [7:0] din;

  always @(posedge clk)
  begin
    if (rst)
    begin
      state <= 2'b00;
      tx <= 1'b1;
      done <= 1'b0;
    end
    else
    begin
      case (state)
        2'b00:
        begin
          $display("Time %t: State=%b, New Data=%0d, TX=%b, Done=%b", $time, state, new_data, tx, done);
          counts <= 0;
          tx <= 1'b1;
          done <= 1'b0;

          if (new_data)
          begin
            state <= 2'b10;
            din <= tx_data;
            tx <= 1'b0;
          end
          else
            state <= 2'b00;
        end

        2'b10:
        begin
          if (counts <= 7)
          begin
            counts <= counts + 1;
            tx <= din[counts];
            state <= 2'b10;
          end
          else
          begin
            counts <= 0;
            tx <= 1'b1;
            state <= 2'b00;
            done <= 1'b1;
          end
        end

        default:
          state <= 2'b00;
      endcase
    end
  end
endmodule