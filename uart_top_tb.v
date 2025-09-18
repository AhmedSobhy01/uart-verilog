`timescale 1us/1ns

// Self-checking testbench for the full UART. Prints PASS or FAIL for each test.
module uart_top_tb;
  localparam DIV = 3;             // baud divisor
  localparam BIT = 16 * DIV;      // clocks per bit

  reg clk = 0, rst = 0, wr_i = 0, rd_i = 0;
  reg rx_drv = 1, loopback = 0;
  reg [2:0] addr_i = 0;
  reg [7:0] din_i = 0;

  wire tx;
  wire [7:0] data_out;
  wire rx = loopback ? tx : rx_drv;

  uart_top dut(clk, rst, wr_i, rd_i, rx, addr_i, din_i, tx, data_out);

  always #5 clk = ~clk;

  integer errors = 0, test_errors = 0;
  integer i, n, t0, t1, cycles = 0;
  reg [7:0] q, sent, got;
  reg got_parity, got_stop;
  reg [7:0] lcr;

  always @(posedge clk) cycles = cycles + 1;

  task check(input ok);
    if (ok !== 1'b1) test_errors = test_errors + 1;
  endtask

  task finish_test(input [8*44-1:0] name);
  begin
    $display("%s %0s", test_errors == 0 ? "PASS" : "FAIL", name);
    errors = errors + test_errors;
    test_errors = 0;
  end
  endtask

  task write_reg(input [2:0] a, input [7:0] d);
  begin
    @(negedge clk); wr_i = 1; addr_i = a; din_i = d;
    @(negedge clk); wr_i = 0;
  end
  endtask

  task read_reg(input [2:0] a);
  begin
    @(negedge clk); rd_i = 1; addr_i = a;
    @(negedge clk); rd_i = 0;
    @(negedge clk); q = data_out;
  end
  endtask

  task setup(input [7:0] line_control);
  begin
    rx_drv = 1; loopback = 0;
    @(negedge clk); rst = 1;
    repeat (4) @(negedge clk);
    rst = 0;
    write_reg(3'h3, 8'h80);
    write_reg(3'h0, DIV);
    write_reg(3'h1, 8'h00);
    lcr = line_control;
    write_reg(3'h3, lcr);
    repeat (2 * BIT) @(posedge clk);
  end
  endtask

  function [7:0] mask(input [7:0] d, input [7:0] l);
    mask = d & (8'hFF >> (3 - l[1:0]));
  endfunction

  // LCR: bit 3 parity enable, bit 4 even parity, bit 5 sticky parity
  function parity_of(input [7:0] d, input [7:0] l);
    parity_of = l[5] ? ~l[4] : (l[4] ? ^mask(d, l) : ~^mask(d, l));
  endfunction

  // Drive one frame on rx, optionally with a wrong parity or stop bit
  task send_frame(input [7:0] d, input bad_parity, input bad_stop);
    integer k;
  begin
    rx_drv = 0; repeat (BIT) @(posedge clk);
    for (k = 0; k < 5 + lcr[1:0]; k = k + 1)
    begin
      rx_drv = d[k]; repeat (BIT) @(posedge clk);
    end
    if (lcr[3])
    begin
      rx_drv = parity_of(d, lcr) ^ bad_parity; repeat (BIT) @(posedge clk);
    end
    rx_drv = ~bad_stop; repeat (BIT) @(posedge clk);
    rx_drv = 1;
  end
  endtask

  // Decode one frame from tx without using the receiver
  task watch_tx;
    integer k, limit;
  begin
    got = 0; got_parity = 0; limit = 40 * BIT;
    while (tx !== 1'b0 && limit > 0)
    begin
      @(posedge clk); limit = limit - 1;
    end
    check(limit > 0);
    t0 = cycles;
    repeat (BIT / 2) @(posedge clk);
    check(tx === 1'b0);
    for (k = 0; k < 5 + lcr[1:0]; k = k + 1)
    begin
      repeat (BIT) @(posedge clk); got[k] = tx;
    end
    if (lcr[3])
    begin
      repeat (BIT) @(posedge clk); got_parity = tx;
    end
    repeat (BIT) @(posedge clk); got_stop = tx;
  end
  endtask

  function [7:0] pattern(input integer k);
    pattern = (k * 37 + 8'h5A) ^ (k << 5);
  endfunction

  initial
  begin
    // Every word length with no, odd, even and sticky parity
    for (n = 0; n < 4; n = n + 1)
    begin
      for (i = 0; i < 5; i = i + 1)
      begin
        setup({2'b00, i == 0 ? 3'b000 : {i > 2, ~i[0], 1'b1}, 1'b0, n[1:0]});
        sent = pattern(n * 5 + i);
        fork
          watch_tx;
          write_reg(3'h0, sent);
        join
        check(got === mask(sent, lcr) && got_stop === 1'b1);
        if (lcr[3]) check(got_parity === parity_of(sent, lcr));
      end
    end
    finish_test("TX frame format, all word lengths and parity");

    for (n = 0; n < 4; n = n + 1)
    begin
      for (i = 0; i < 5; i = i + 1)
      begin
        setup({2'b00, i == 0 ? 3'b000 : {i > 2, ~i[0], 1'b1}, 1'b0, n[1:0]});
        sent = pattern(n * 5 + i);
        send_frame(sent, 1'b0, 1'b0);
        repeat (BIT) @(posedge clk);
        read_reg(3'h5); check(q[0] === 1'b1 && q[3:1] === 3'b000);
        read_reg(3'h0); check(q === mask(sent, lcr));
        read_reg(3'h5); check(q[0] === 1'b0);
      end
    end
    finish_test("RX data reaches the register interface");

    // Queue 16 bytes: each must be sent once, in order, at the exact baud rate
    setup(8'h03);
    fork
      for (n = 0; n < 16; n = n + 1) write_reg(3'h0, pattern(n));
      for (i = 0; i < 16; i = i + 1)
      begin
        t1 = t0; watch_tx;
        check(got === pattern(i));
        if (i > 0) check(t0 - t1 == 10 * BIT);
      end
    join
    finish_test("TX sends 16 queued bytes at the right rate");

    setup(8'h03);
    for (n = 0; n < 16; n = n + 1) send_frame(pattern(n), 1'b0, 1'b0);
    repeat (BIT) @(posedge clk);
    for (n = 0; n < 16; n = n + 1)
    begin
      read_reg(3'h0); check(q === pattern(n));
    end
    finish_test("RX receives 16 back-to-back bytes");

    // 5 data bits with STB set means 1.5 stop bits
    for (n = 0; n < 2; n = n + 1)
    begin
      setup(n == 0 ? 8'h04 : 8'h0C);
      fork
        begin
          write_reg(3'h0, 8'h15); write_reg(3'h0, 8'h0A);
        end
        begin
          watch_tx; t1 = t0; watch_tx;
        end
      join
      check(2 * (t0 - t1) == (n == 0 ? 15 : 17) * BIT);
    end
    finish_test("TX 1.5 stop bits, with and without parity");

    setup(8'h1B);
    send_frame(8'h47, 1'b1, 1'b0); repeat (BIT) @(posedge clk);
    read_reg(3'h5); check(q[2] === 1'b1 && q[3] === 1'b0);
    send_frame(8'h47, 1'b0, 1'b0); repeat (BIT) @(posedge clk);
    read_reg(3'h5); check(q[2] === 1'b0);
    send_frame(8'h47, 1'b0, 1'b1); repeat (2 * BIT) @(posedge clk);
    read_reg(3'h5); check(q[3] === 1'b1);
    finish_test("Parity and framing errors are reported");

    setup(8'h03);
    for (n = 0; n < 17; n = n + 1) send_frame(pattern(n), 1'b0, 1'b0);
    repeat (BIT) @(posedge clk);
    read_reg(3'h5); check(q[1] === 1'b1);
    read_reg(3'h5); check(q[1] === 1'b0);
    finish_test("Overrun stays set until LSR is read");

    setup(8'h03);
    read_reg(3'h5); check(q[6:5] === 2'b11);
    write_reg(3'h0, 8'hA5); write_reg(3'h0, 8'h3C);
    repeat (4) @(posedge clk);
    read_reg(3'h5); check(q[6:5] === 2'b00);
    repeat (15 * BIT) @(posedge clk);
    read_reg(3'h5); check(q[6:5] === 2'b01);
    repeat (15 * BIT) @(posedge clk);
    read_reg(3'h5); check(q[6:5] === 2'b11);
    finish_test("LSR transmitter empty flags");

    setup(8'h03);
    send_frame(8'h77, 1'b0, 1'b0); repeat (BIT) @(posedge clk);
    write_reg(3'h2, 8'h02);
    repeat (3) @(posedge clk);
    read_reg(3'h5); check(q[0] === 1'b0);
    finish_test("FCR clears the receive FIFO");

    setup(8'h1B);
    loopback = 1;
    for (n = 0; n < 16; n = n + 1) write_reg(3'h0, pattern(n + 40));
    repeat (16 * 11 * BIT + 4 * BIT) @(posedge clk);
    for (n = 0; n < 16; n = n + 1)
    begin
      read_reg(3'h0); check(q === pattern(n + 40));
    end
    finish_test("Loopback of 16 bytes with even parity");

    if (errors == 0) $display("ALL TESTS PASSED");
    else $display("%0d CHECKS FAILED", errors);
    $finish;
  end

  // Stop if the design hangs
  initial
  begin
    repeat (9000 * BIT) @(posedge clk);
    $display("FAIL timeout, the design is stuck");
    $finish;
  end
endmodule
