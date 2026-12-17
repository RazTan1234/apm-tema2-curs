`timescale 1ns / 1ps

// Testbench pentru AUTOMAT_TOP (top-ul de placa + RTL-ul generat de Vitis HLS).
//
// Filtrul de monede este scurtat la FILTRU = 16 tacte (pe placa: 25 000 000 = 0,25 s).
// Switch-urile se schimba pe "segmente"; doua segmente la rand au mereu valori diferite:
//   - segment SCURT: 1..8 tacte, mai putin decat filtrul -> automatul NU trebuie sa-l vada;
//   - segment LUNG : FILTRU + 80 tacte -> automatul a reactionat sigur (sincronizare,
//     filtru, latenta HLS). In fiecare tact al segmentului, LED-urile trebuie sa arate
//     starea veche sau starea noua (o singura schimbare), iar la final starea noua.
// In plus, in FIECARE tact, LED-urile pot fi doar 000 (S0), 011 (S1) sau 101 (S2).
//
// 1. Scenariul demo, inclusiv pasul limita: SW0 si apoi, la 3 tacte, SW1 -> nu se da nimic.
// 2. 4000 de segmente aleatoare si apasari pe BTNC, comparate cu un model al automatului.
//
// LED = {EB2, EB1, ESB}; SW = {SW1 (10 lei), SW0 (5 lei)}.
// La final afiseaza "TEST PASSED" sau "TEST FAILED" (~4 ms simulati).
module AUTOMAT_TOP_TB;
    localparam integer FILTRU    = 16;
    localparam integer LUNG      = FILTRU + 80;
    localparam integer SCURT_MAX = 8;
    localparam integer N_ALEATOR = 4000;

    reg        clk  = 1'b0;
    reg  [1:0] sw   = 2'b00;
    reg        btnc = 1'b0;
    wire [2:0] led;

    AUTOMAT_TOP #(.FILTRU_CICLURI(FILTRU)) dut (
        .CLK100MHZ (clk),
        .SW        (sw),
        .BTNC      (btnc),
        .LED       (led)
    );

    always #5 clk = ~clk; // 100MHz

    // ---------------- modelul automatului ----------------
    integer stare  = 0;     // 0 = S0, 1 = S1, 2 = S2
    reg [1:0] acceptat = 2'b00; // ultima valoare a switch-urilor tinuta un segment LUNG

    function integer urmatoare;
        input integer s;
        input [1:0]   m;    // {B2, B1}
        begin
            case (s)
                0:       urmatoare = (m == 2'b01) ? 1 : (m == 2'b10) ? 2 : 0;
                1:       urmatoare = (m == 2'b00) ? 0 : 1;
                2:       urmatoare = (m == 2'b00) ? 0 : 2;
                default: urmatoare = 0;
            endcase
        end
    endfunction

    function [2:0] leduri;  // {EB2, EB1, ESB}
        input integer s;
        begin
            case (s)
                1:       leduri = 3'b011; // cola + rest 2 lei
                2:       leduri = 3'b101; // cola + rest 7 lei
                default: leduri = 3'b000;
            endcase
        end
    endfunction

    integer erori = 0, verificari = 0, segment = 0;
    integer seed = 2026;

    // In fiecare tact: doar combinatii posibile pe LED-uri.
    always @(negedge clk) begin
        if (led !== 3'b000 && led !== 3'b011 && led !== 3'b101) begin
            erori = erori + 1;
            if (erori <= 20)
                $display("EROARE la %0t ns: LED = %b, combinatie imposibila", $time, led);
        end
    end

    // Tine o stare noua timp de LUNG tacte si verifica tranzitia vechi -> nou.
    task asteapta_tranzitie;
        input integer vechi;
        input integer nou;
        integer i;
        reg schimbat;
        begin
            schimbat = 1'b0;
            for (i = 0; i < LUNG; i = i + 1) begin
                @(negedge clk);
                verificari = verificari + 1;
                if (led === leduri(nou) && leduri(nou) !== leduri(vechi))
                    schimbat = 1'b1;
                if (!(led === leduri(nou) || (led === leduri(vechi) && !schimbat))) begin
                    erori = erori + 1;
                    if (erori <= 20)
                        $display("EROARE segment %0d, tact %0d: SW=%b BTNC=%b LED=%b, asteptat %b (S%0d -> S%0d)",
                                 segment, i, sw, btnc, led, leduri(nou), vechi, nou);
                end
            end
            if (led !== leduri(nou)) begin
                erori = erori + 1;
                if (erori <= 20)
                    $display("EROARE segment %0d la final: SW=%b BTNC=%b LED=%b, asteptat %b (S%0d)",
                             segment, sw, btnc, led, leduri(nou), nou);
            end
        end
    endtask

    // Segment LUNG: switch-urile = v; automatul trebuie sa treaca in urmatoare(stare, v).
    task lung;
        input [1:0] v;
        integer vechi;
        begin
            segment = segment + 1;
            @(negedge clk);
            sw       = v;
            acceptat = v;
            vechi    = stare;
            stare    = urmatoare(stare, v);
            asteapta_tranzitie(vechi, stare);
        end
    endtask

    // Segment SCURT: switch-urile = v doar n tacte (n < FILTRU); automatul nu il vede.
    task scurt;
        input [1:0]   v;
        input integer n;
        integer i;
        begin
            segment = segment + 1;
            @(negedge clk);
            sw = v;
            for (i = 1; i < n; i = i + 1) begin
                @(negedge clk);
                verificari = verificari + 1;
                if (led !== leduri(stare)) begin
                    erori = erori + 1;
                    if (erori <= 20)
                        $display("EROARE segment %0d (scurt): SW=%b LED=%b, asteptat %b (S%0d)",
                                 segment, sw, led, leduri(stare), stare);
                end
            end
        end
    endtask

    // Apasa BTNC un segment LUNG (switch-urile raman neschimbate), apoi il elibereaza.
    // Se apeleaza doar dupa un segment LUNG.
    task reset_buton;
        integer vechi;
        begin
            segment = segment + 1;
            @(negedge clk);
            btnc  = 1'b1;
            vechi = stare;
            stare = 0;                                 // cat timp BTNC e apasat: S0
            asteapta_tranzitie(vechi, stare);
            segment = segment + 1;
            @(negedge clk);
            btnc  = 1'b0;
            vechi = stare;
            stare = urmatoare(0, acceptat);            // monedele inca introduse conteaza
            asteapta_tranzitie(vechi, stare);
        end
    endtask

    integer k, alegere;
    reg [1:0] v, pas2;
    reg ultimul_lung;

    initial begin
        // ---------------- pornire ----------------
        asteapta_tranzitie(0, 0);
        $display("Pornire: LED = %b (S0, asteptare)", led);

        // ---------------- 1. scenariul demo ----------------
        lung(2'b01); $display("SW0 sus (5 lei)           -> LED = %b (cola + rest 2 lei)", led);
        lung(2'b00); $display("SW0 jos                   -> LED = %b (asteptare)", led);
        lung(2'b10); $display("SW1 sus (10 lei)          -> LED = %b (cola + rest 7 lei)", led);
        lung(2'b00); $display("SW1 jos                   -> LED = %b (asteptare)", led);

        // PASUL LIMITA: SW0 si, dupa 3 tacte, SW1 (practic deodata) -> nu se da nimic
        scurt(2'b01, 3);
        lung(2'b11); $display("PASUL LIMITA: SW0 + SW1   -> LED = %b (nu se da nimic)", led);
        lung(2'b00); $display("ambele jos                -> LED = %b", led);

        // a doua moneda, cand automatul a dat deja cola, nu schimba nimic
        lung(2'b01);
        lung(2'b11); $display("5 lei, apoi si 10 lei     -> LED = %b (ramane 5 lei)", led);
        lung(2'b01);
        lung(2'b00);

        // ambele sus (nimic), apoi cobor doar SW1: ramane moneda de 5 lei
        lung(2'b11);
        lung(2'b01); $display("ambele, apoi cobor SW1    -> LED = %b (5 lei)", led);
        lung(2'b00);

        // reset cu moneda de 5 lei inca introdusa
        lung(2'b01);
        reset_buton; $display("BTNC apasat si eliberat   -> LED = %b (5 lei inca sus)", led);
        lung(2'b00);

        // vibratii (bounce) la ridicarea SW0
        scurt(2'b01, 2); scurt(2'b00, 1); scurt(2'b01, 3); scurt(2'b00, 2);
        lung(2'b01); $display("SW0 cu vibratii           -> LED = %b", led);
        // impulsuri scurte, ignorate
        scurt(2'b11, SCURT_MAX); lung(2'b01);
        scurt(2'b00, SCURT_MAX); lung(2'b01);
        lung(2'b00);
        scurt(2'b10, SCURT_MAX); lung(2'b00);
        scurt(2'b11, SCURT_MAX); lung(2'b00);
        $display("Impulsuri scurte ignorate  -> LED = %b", led);
        $display("Scenariul demo: %0d erori", erori);

        // ---------------- 2. segmente aleatoare ----------------
        ultimul_lung = 1'b1;
        for (k = 0; k < N_ALEATOR; k = k + 1) begin
            pas2 = $unsigned($random(seed)) % 3;
            v = sw + 2'd1 + pas2;  // sw+1, sw+2 sau sw+3: mereu diferit de valoarea curenta
            alegere = $unsigned($random(seed)) % 10;
            if (alegere < 3) begin
                scurt(v, 1 + ($unsigned($random(seed)) % SCURT_MAX));
                ultimul_lung = 1'b0;
            end else begin
                lung(v);
                ultimul_lung = 1'b1;
                if (alegere == 9)
                    reset_buton;
            end
        end
        if (!ultimul_lung)
            lung(sw + 2'd1);

        $display("Segmente: %0d, verificari: %0d, erori: %0d", segment, verificari, erori);
        if (erori == 0) $display("TEST PASSED");
        else            $display("TEST FAILED");
        $finish;
    end
endmodule
