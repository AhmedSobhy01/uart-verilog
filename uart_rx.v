module uart_rx #(parameter clk_freq = 1000000, parameter baud_rate = 9600) (
  output reg [7:0] rx_data,
  output reg done,
  input clk,
  input rst,
  input rx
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

  // FSM: 0 Idle, 1 Transfer
  reg [3:0] counts = 0;
  reg state = 0;

  always @(posedge u_clk)
  begin
    if (rst)
    begin
      counts <= 0;
      rx_data <= 8'h00;
      done <= 1'b0;
    end
    else
    begin
      case (state)
        1'b0:
        begin
          counts <= 0;
          rx_data <= 8'h00;
          done <= 1'b0;
          
          if (rx == 1'b0)
            state <= 1'b1;
        end
        
        1'b1:
        begin
          if (counts <= 7)
          begin
            counts <= counts + 1;
            rx_data <= {rx, rx_data[7:1]};
          end
          else
          begin
            counts <= 0;
            done <= 1'b1;
            state <= 1'b0;
          end
        end

        default:
          state <= 1'b0;
      endcase
    end
  end
endmodule
