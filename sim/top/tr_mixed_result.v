`timescale 1ns/1ps
// RESULT monitor for exp_mixed_clk: counts pulses by edge (domain-safe when
// the two nodes run on different can_clk frequencies).
module tr5m;
  integer ok1=0, st1=0, st0=0, result_ns=2500000; reg [31:0] dv;
  always @(posedge exp.n1.u_can_ch0.u_tx_path_core.u_bsp.rx_ok_pulse) ok1=ok1+1;
  always @(posedge exp.n1.u_can_ch0.u_tx_path_core.u_bsp.stuff_error) st1=st1+1;
  always @(posedge exp.n0.u_can_ch0.u_tx_path_core.u_bsp.stuff_error) st0=st0+1;
  initial begin
    if (!$value$plusargs("RESULT_NS=%d", result_ns)) result_ns=2500000;
    if (result_ns < 1) $fatal(1, "RESULT_NS must be at least 1 ns");
    #(result_ns);
    if(!$value$plusargs("DATA=%h", dv)) dv=0;
    if (exp.n0.u_can_ch0.tseg1 !== exp.btr0[3:0] ||
        exp.n0.u_can_ch0.tseg2 !== exp.btr0[6:4] ||
        exp.n0.u_can_ch0.sjw !== exp.btr0[8:7])
      $fatal(1, "Node 0 BTR mismatch: requested=%03h actual=%0h%0h%0h",
             exp.btr0[8:0], exp.n0.u_can_ch0.sjw, exp.n0.u_can_ch0.tseg2, exp.n0.u_can_ch0.tseg1);
    if (exp.n1.u_can_ch0.tseg1 !== exp.btr1[3:0] ||
        exp.n1.u_can_ch0.tseg2 !== exp.btr1[6:4] ||
        exp.n1.u_can_ch0.sjw !== exp.btr1[8:7])
      $fatal(1, "Node 1 BTR mismatch: requested=%03h actual=%0h%0h%0h",
             exp.btr1[8:0], exp.n1.u_can_ch0.sjw, exp.n1.u_can_ch0.tseg2, exp.n1.u_can_ch0.tseg1);
    $display("RESULT result_ns=%0d clk0_half_ps=%0d clk1_half_ps=%0d btr0=%03h btr1=%03h data=%02h n1_rx_ok=%0d n1_stuff_err=%0d n0_stuff_err=%0d",
             result_ns, exp.h0, exp.h1, exp.btr0[8:0], exp.btr1[8:0], dv[7:0], ok1, st1, st0);
    $finish;
  end
endmodule
