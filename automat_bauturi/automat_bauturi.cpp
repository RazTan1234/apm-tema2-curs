// Automat de bauturi (Coca-Cola) - automat Moore cu 3 stari.
// Functia de top pentru Vitis HLS: automat_bauturi
//
// Monede: B1 = 5 lei (SW0), B2 = 10 lei (SW1). Cola costa 3 lei.
// Iesiri: ESB = iese cola (LED0), EB1 = rest 2 lei = 5 - 3 (LED1), EB2 = rest 7 lei = 10 - 3 (LED2).
// rst   : reset sincron (BTNC): starea urmatoare devine S0.
//
// Un apel al functiei = un pas al automatului:
//   1. iesirile se calculeaza NUMAI din starea curenta (de aceea e automat Moore);
//   2. starea urmatoare se calculeaza din starea curenta si din intrari.
//
// Tabelul de tranzitii (starea urmatoare, dupa B1 B2), cand rst = 0:
//               B1B2=00  B1B2=01  B1B2=10  B1B2=11
//   S0 (00)       S0       S2       S1       S0     <- din asteptare se pleaca doar cu O SINGURA moneda
//   S1 (01)       S0       S1       S1       S1     <- ramane in S1 cat timp un switch e sus
//   S2 (10)       S0       S2       S2       S2     <- ramane in S2 cat timp un switch e sus
//   cod 11        S0       S0       S0       S0     (nefolosit; daca s-ar ajunge aici, revine in S0)
//
// Tabelul iesirilor:     ESB EB1 EB2
//   S0                    0   0   0
//   S1                    1   1   0
//   S2                    1   0   1

#include "automat_bauturi.h"

void automat_bauturi(bit_t rst, bit_t B1, bit_t B2, bit_t *ESB, bit_t *EB1, bit_t *EB2)
{
    // ap_ctrl_hs: blocul are ap_start/ap_done; pe placa ap_start este tinut pe 1,
    // deci automatul face un pas la fiecare executie.
    // ap_vld: fiecare iesire are un semnal "valid"; top-ul Verilog memoreaza iesirile
    // cand sunt valide, asa ca LED-urile sunt stabile oricare ar fi latenta generata.
#pragma HLS INTERFACE mode=ap_ctrl_hs port=return
#pragma HLS INTERFACE mode=ap_none port=rst
#pragma HLS INTERFACE mode=ap_none port=B1
#pragma HLS INTERFACE mode=ap_none port=B2
#pragma HLS INTERFACE mode=ap_vld port=ESB
#pragma HLS INTERFACE mode=ap_vld port=EB1
#pragma HLS INTERFACE mode=ap_vld port=EB2

    // Registrul de stare: "static" isi pastreaza valoarea intre apeluri,
    // deci HLS il implementeaza ca registru (2 bistabile). La pornire: S0.
    static stare_t stare = S0_ASTEPTARE;

    // 1. Iesirile (Moore): depind numai de starea curenta.
    bit_t esb = 0, eb1 = 0, eb2 = 0;
    if (stare == S1_5LEI) {
        esb = 1; // cola
        eb1 = 1; // rest 2 lei
    } else if (stare == S2_10LEI) {
        esb = 1; // cola
        eb2 = 1; // rest 7 lei
    }
    *ESB = esb;
    *EB1 = eb1;
    *EB2 = eb2;

    // 2. Starea urmatoare.
    stare_t urmatoare;
    if (rst) {
        urmatoare = S0_ASTEPTARE;
    } else {
        switch (stare) {
        case S0_ASTEPTARE:
            if (B1 && !B2)
                urmatoare = S1_5LEI;      // doar moneda de 5 lei
            else if (B2 && !B1)
                urmatoare = S2_10LEI;     // doar moneda de 10 lei
            else
                urmatoare = S0_ASTEPTARE; // nicio moneda sau ambele deodata: nu face nimic
            break;
        case S1_5LEI:
            urmatoare = (B1 || B2) ? S1_5LEI : S0_ASTEPTARE;
            break;
        case S2_10LEI:
            urmatoare = (B1 || B2) ? S2_10LEI : S0_ASTEPTARE;
            break;
        default:
            urmatoare = S0_ASTEPTARE;     // codul 11, nefolosit
            break;
        }
    }
    stare = urmatoare;
}
