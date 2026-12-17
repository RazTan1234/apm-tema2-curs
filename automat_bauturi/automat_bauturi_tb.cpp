// Testbench pentru C Simulation (Vitis HLS).
//
// Fiecare apel al functiei automat_bauturi = un pas al automatului. Iesirile arata
// starea in care este automatul LA apel (Moore), deci efectul unei monede se vede
// la apelul urmator.
//
// 1. Scenariul demo-ului de pe placa, pas cu pas, cu iesirile asteptate scrise de mana.
// 2. Test exhaustiv: TOATE secventele de intrari (rst, B1, B2) de lungime 1..6, fiecare
//    pornind din S0 (dupa un pas cu rst = 1). La fiecare apel se verifica toate cele 3
//    iesiri fata de un model de referinta scris separat, ca tabele.
//    Se verifica si ca s-au parcurs toate cele 3 stari x 8 intrari = 24 de tranzitii.
//
// Inainte de fiecare apel, iesirile primesc valoarea opusa celei asteptate, ca sa se
// vada si cazul in care automatul nu ar scrie o iesire.
//
// main() intoarce 0 doar daca nu exista nicio eroare: asa decide Vitis HLS daca testul trece.

#include <cstdio>
#include "automat_bauturi.h"

// ---------------- modelul de referinta ----------------
// starea urmatoare: [stare][B1 * 2 + B2], cand rst = 0
static const int URMATOARE[3][4] = {
    /* S0 */ {0, 2, 1, 0},
    /* S1 */ {0, 1, 1, 1},
    /* S2 */ {0, 2, 2, 2},
};
// iesirile: [stare] -> {ESB, EB1, EB2}
static const int IESIRI[3][3] = {
    /* S0 */ {0, 0, 0},
    /* S1 */ {1, 1, 0},
    /* S2 */ {1, 0, 1},
};

static int  stare_model = 0;      // la pornire automatul este in S0
static long erori = 0;
static long verificari = 0;
static bool acoperit[3][8] = {};  // [stare][rst*4 + B1*2 + B2]

// Un pas: apeleaza automatul, compara iesirile cu modelul si avanseaza modelul.
// Intoarce iesirile primite, ca numar ESB*4 + EB1*2 + EB2.
static int pas(int rst, int b1, int b2)
{
    const int *astept = IESIRI[stare_model];
    bit_t ESB = !astept[0], EB1 = !astept[1], EB2 = !astept[2];

    automat_bauturi(rst, b1, b2, &ESB, &EB1, &EB2);

    verificari++;
    if ((int)ESB != astept[0] || (int)EB1 != astept[1] || (int)EB2 != astept[2]) {
        if (erori < 20)
            printf("EROARE: stare S%d, rst=%d B1=%d B2=%d -> ESB=%d EB1=%d EB2=%d, asteptat %d %d %d\n",
                   stare_model, rst, b1, b2, (int)ESB, (int)EB1, (int)EB2,
                   astept[0], astept[1], astept[2]);
        erori++;
    }

    acoperit[stare_model][rst * 4 + b1 * 2 + b2] = true;
    stare_model = rst ? 0 : URMATOARE[stare_model][b1 * 2 + b2];
    return (int)ESB * 4 + (int)EB1 * 2 + (int)EB2;
}

// ---------------- 1. scenariul demo, cu valori scrise de mana ----------------
struct PasDemo {
    const char *descriere;
    int rst, b1, b2;
    int esb, eb1, eb2; // iesirile asteptate la acest apel
};

static const PasDemo DEMO[] = {
    // descriere                                  rst B1 B2  ESB EB1 EB2
    {"pornire: asteptare (S0)",                    0, 0, 0,   0,  0,  0},
    {"urc SW0: introduc 5 lei",                    0, 1, 0,   0,  0,  0},
    {"S1: cola + rest 2 lei",                      0, 1, 0,   1,  1,  0},
    {"cobor SW0",                                  0, 0, 0,   1,  1,  0},
    {"inapoi in S0",                               0, 0, 0,   0,  0,  0},
    {"urc SW1: introduc 10 lei",                   0, 0, 1,   0,  0,  0},
    {"S2: cola + rest 7 lei",                      0, 0, 1,   1,  0,  1},
    {"cobor SW1",                                  0, 0, 0,   1,  0,  1},
    {"inapoi in S0",                               0, 0, 0,   0,  0,  0},
    {"PASUL LIMITA: 5 lei si 10 lei deodata",      0, 1, 1,   0,  0,  0},
    {"ambele monede: tot S0, nu se da nimic",      0, 1, 1,   0,  0,  0},
    {"ambele monede: tot S0, nu se da nimic",      0, 1, 1,   0,  0,  0},
    {"cobor ambele",                               0, 0, 0,   0,  0,  0},
    {"introduc 5 lei",                             0, 1, 0,   0,  0,  0},
    {"S1; mai introduc si 10 lei",                 0, 1, 1,   1,  1,  0},
    {"ramane S1 (a doua moneda nu schimba nimic)", 0, 1, 1,   1,  1,  0},
    {"cobor 10 lei, 5 lei inca sus",               0, 1, 0,   1,  1,  0},
    {"apas BTNC (reset), 5 lei inca sus",          1, 1, 0,   1,  1,  0},
    {"cat timp tin BTNC: S0",                      1, 1, 0,   0,  0,  0},
    {"eliberez BTNC: inca S0",                     0, 1, 0,   0,  0,  0},
    {"5 lei inca introdusi: din nou S1",           0, 1, 0,   1,  1,  0},
    {"cobor SW0",                                  0, 0, 0,   1,  1,  0},
    {"inapoi in S0",                               0, 0, 0,   0,  0,  0},
    {"reset in S0, fara monede",                   1, 0, 0,   0,  0,  0},
    {"ramane S0",                                  0, 0, 0,   0,  0,  0},
};

int main()
{
    // ---- 1. scenariul demo ----
    int n_demo = sizeof(DEMO) / sizeof(DEMO[0]);
    long erori_demo = 0;
    printf("Scenariul demo (iesirile arata starea de la momentul apelului):\n");
    for (int i = 0; i < n_demo; i++) {
        const PasDemo &p = DEMO[i];
        int iesiri = pas(p.rst, p.b1, p.b2);
        int esb = (iesiri >> 2) & 1, eb1 = (iesiri >> 1) & 1, eb2 = iesiri & 1;
        bool ok = esb == p.esb && eb1 == p.eb1 && eb2 == p.eb2;
        if (!ok) erori_demo++;
        printf("  %2d. %-44s rst=%d B1=%d B2=%d -> ESB=%d EB1=%d EB2=%d  %s\n",
               i + 1, p.descriere, p.rst, p.b1, p.b2, esb, eb1, eb2, ok ? "OK" : "GRESIT");
    }
    erori += erori_demo;
    printf("Scenariul demo: %d pasi, %ld erori\n\n", n_demo, erori_demo);

    // ---- 2. test exhaustiv ----
    long secvente = 0;
    for (int lungime = 1; lungime <= 6; lungime++) {
        long total = 1L << (3 * lungime); // 8^lungime
        for (long cod = 0; cod < total; cod++) {
            pas(1, 0, 0); // reset: automatul ajunge in S0
            long c = cod;
            for (int k = 0; k < lungime; k++) {
                int simbol = (int)(c & 7); // rst B1 B2
                c >>= 3;
                pas((simbol >> 2) & 1, (simbol >> 1) & 1, simbol & 1);
            }
            secvente++;
        }
    }
    int tranzitii = 0;
    for (int s = 0; s < 3; s++)
        for (int x = 0; x < 8; x++)
            if (acoperit[s][x]) tranzitii++;
    if (tranzitii != 24) erori++;
    printf("Test exhaustiv: %ld secvente, %ld verificari in total, %d/24 tranzitii acoperite\n",
           secvente, verificari, tranzitii);

    if (erori == 0) printf("\nTEST PASSED: 0 erori\n");
    else            printf("\nTEST FAILED: %ld erori\n", erori);
    return erori == 0 ? 0 : 1;
}
