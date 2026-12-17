`timescale 1ns / 1ps

// Top-level pentru placa Nexys A7-100T.
// Leaga automatul generat de Vitis HLS (automat_bauturi) la switch-uri, buton si LED-uri.
//
//   SW[0]  = B1, moneda de 5 lei   (sus = moneda introdusa)
//   SW[1]  = B2, moneda de 10 lei  (sus = moneda introdusa)
//   BTNC   = reset (cat timp e apasat, automatul este tinut in S0)
//   LED[0] = ESB, iese cola
//   LED[1] = EB1, rest 2 lei
//   LED[2] = EB2, rest 7 lei
//
// Drumul de la switch-uri la automat:
//   1. Sincronizare cu 2 bistabile: switch-urile si butonul nu sunt sincrone cu ceasul.
//   2. Filtru "moneda stabila": perechea {SW1, SW0} ajunge la automat abia dupa ce a stat
//      neschimbata FILTRU_CICLURI tacte (implicit 25 000 000 = 0,25 s la 100 MHz).
//      - dispar vibratiile contactelor (bounce);
//      - doua switch-uri ridicate "in acelasi timp" (la mai putin de 0,25 s unul de altul)
//        ajung la automat deodata, ca B1B2 = 11, nu unul dupa altul. Fara filtru, la 100 MHz,
//        automatul ar vedea mereu intai switch-ul ridicat primul si ar da cola pentru el.
//
// Modulul HLS are protocolul ap_ctrl_hs: ap_start este tinut pe 1, deci automatul face
// un pas dupa altul, continuu. Iesirile au semnal ap_vld; LED-urile se actualizeaza la
// sfarsitul fiecarui pas (ap_done), cu iesirile scrise in acel pas. Asa LED-urile sunt
// corecte si stabile oricare ar fi latenta generata de HLS (Vitis HLS 2023.1, 2025.2 ...).
// Numele portului de reset din modulul HLS: HLS poate redenumi "rst" (ex. "rst_r").
// create_project.tcl il citeste din RTL-ul generat si defineste RST_PORT.
`ifndef RST_PORT
`define RST_PORT rst
`endif

module AUTOMAT_TOP #(
    parameter integer FILTRU_CICLURI = 25_000_000
)(
    input  wire       CLK100MHZ,
    input  wire [1:0] SW,
    input  wire       BTNC,
    output wire [2:0] LED
);
    // ---------------- 1. sincronizare (2 bistabile) ----------------
    (* ASYNC_REG = "TRUE" *) reg [2:0] intrari_meta = 3'b000;
    (* ASYNC_REG = "TRUE" *) reg [2:0] intrari_sync = 3'b000;

    always @(posedge CLK100MHZ) begin
        intrari_meta <= {BTNC, SW};
        intrari_sync <= intrari_meta;
    end

    wire [1:0] sw_sync   = intrari_sync[1:0]; // {SW1, SW0}
    wire       btnc_sync = intrari_sync[2];

    // ---------------- 2. filtrul "moneda stabila" ----------------
    localparam integer          LATIME = $clog2(FILTRU_CICLURI + 1);
    localparam [LATIME-1:0]     PRAG   = FILTRU_CICLURI - 1;

    reg [1:0]        candidat = 2'b00;            // ultima valoare citita de la switch-uri
    reg [LATIME-1:0] stabil   = {LATIME{1'b0}};   // de cate tacte nu s-a schimbat
    reg [1:0]        monede   = 2'b00;            // valoarea acceptata: {B2, B1}

    always @(posedge CLK100MHZ) begin
        if (sw_sync != candidat) begin
            candidat <= sw_sync;                  // s-a schimbat ceva: numaram de la 0
            stabil   <= {LATIME{1'b0}};
        end else if (stabil == PRAG) begin
            monede   <= candidat;                 // a stat neschimbata destul: o acceptam
        end else begin
            stabil   <= stabil + 1'b1;
        end
    end

    // ---------------- 3. reset la pornire ----------------
    // ap_rst (logica de control HLS) in primele 16 tacte; rst-ul automatului inca pana la
    // tactul 63, ca automatul sa porneasca sigur din S0.
    reg [5:0] por_count = 6'd0;
    wire por_ctrl = (por_count < 6'd16);
    wire por_fsm  = (por_count != 6'd63);

    always @(posedge CLK100MHZ)
        if (por_fsm)
            por_count <= por_count + 1'b1;

    // ---------------- 4. automatul generat de Vitis HLS ----------------
    wire esb, eb1, eb2;
    wire esb_vld, eb1_vld, eb2_vld;
    wire pas_gata;

    automat_bauturi automat (
        .ap_clk     (CLK100MHZ),
        .ap_rst     (por_ctrl),
        .ap_start   (1'b1),
        .ap_done    (pas_gata),
        .ap_idle    (),
        .ap_ready   (),
        .`RST_PORT  (btnc_sync | por_fsm),
        .B1         (monede[0]),
        .B2         (monede[1]),
        .ESB        (esb),
        .ESB_ap_vld (esb_vld),
        .EB1        (eb1),
        .EB1_ap_vld (eb1_vld),
        .EB2        (eb2),
        .EB2_ap_vld (eb2_vld)
    );

    // ---------------- 5. LED-urile ----------------
    // iesiri_pas tine minte iesirile scrise deja in pasul curent; la ap_done toate cele
    // trei sunt scrise, iar LED-urile primesc valorile lor deodata.
    reg [2:0] iesiri_pas = 3'b000;
    reg [2:0] led_q      = 3'b000;

    wire [2:0] iesiri_acum = {
        eb2_vld ? eb2 : iesiri_pas[2],
        eb1_vld ? eb1 : iesiri_pas[1],
        esb_vld ? esb : iesiri_pas[0]
    };

    always @(posedge CLK100MHZ) begin
        if (por_ctrl) begin
            iesiri_pas <= 3'b000;
            led_q      <= 3'b000;
        end else begin
            iesiri_pas <= iesiri_acum;
            if (pas_gata)
                led_q <= iesiri_acum;
        end
    end

    assign LED = led_q; // {EB2, EB1, ESB}
endmodule
