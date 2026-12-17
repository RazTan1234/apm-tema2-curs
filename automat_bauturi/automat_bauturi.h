#ifndef AUTOMAT_BAUTURI_H
#define AUTOMAT_BAUTURI_H

#include <ap_int.h>

typedef ap_uint<1> bit_t;
typedef ap_uint<2> stare_t;

// Codurile starilor. Registrul de stare are 2 biti; codul 3 nu este folosit.
enum {
    S0_ASTEPTARE = 0, // nicio moneda: nu se da nimic
    S1_5LEI      = 1, // moneda de 5 lei: cola + rest 2 lei
    S2_10LEI     = 2  // moneda de 10 lei: cola + rest 7 lei
};

// Un apel = un pas (un tact) al automatului.
//   rst = 1 -> starea urmatoare este S0 (reset sincron, butonul BTNC)
//   B1  = moneda de 5 lei, B2 = moneda de 10 lei
//   ESB = iese cola, EB1 = rest 2 lei, EB2 = rest 7 lei
void automat_bauturi(bit_t rst, bit_t B1, bit_t B2, bit_t *ESB, bit_t *EB1, bit_t *EB2);

#endif
