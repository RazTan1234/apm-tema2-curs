# Tema 2 curs practic - Automat de bauturi (Coca-Cola), Vitis HLS pe Nexys A7-100T

Automatul primeste o moneda de 5 lei sau de 10 lei si da o Coca-Cola de 3 lei, plus restul:
2 lei la moneda de 5, 7 lei la moneda de 10. Este un **automat Moore cu 3 stari**, scris in C++
pentru Vitis HLS. Top-ul Verilog leaga modulul generat de pinii placii.

## Pe scurt: cum ajungi pe placa
1. **Vivado:** Tools -> Run Tcl Script... -> `create_project.tcl`. Atat.
   Prima data, scriptul ruleaza singur HLS-ul (C Simulation + C Synthesis, 1-3 minute, Vivado pare blocat),
   cu Vitis HLS instalat langa Vivado (ex. `C:/Xilinx/Vitis_HLS/2023.1` sau `C:/Xilinx/2025.2/Vitis`), apoi
   creeaza proiectul. Daca nu gaseste Vitis HLS, iti spune sa rulezi manual `vitis_hls -f run_hls.tcl`
   din folderul repo-ului.
2. **Simulare (recomandat):** Run Simulation -> Run Behavioral Simulation. In Tcl Console trebuie sa apara `TEST PASSED`.
3. **Placa:** Generate Bitstream -> Open Hardware Manager -> Open Target -> Auto Connect -> Program Device.

HLS manual (optional): Vitis HLS 2023.1: `vitis_hls -f run_hls.tcl`. Vitis 2025.2: File -> Open Workspace ->
folderul repo-ului, apoi C SIMULATION si C SYNTHESIS pe componenta `automat_bauturi`. Dupa o modificare in
codul C, sterge folderul `automat_hls/` si ruleaza din nou `create_project.tcl`.

Pe Windows, pune folderul intr-o cale **fara spatii si fara diacritice** (ex. `C:\APM\apm-tema2-curs`).

## Ce contine
| Fisier | Ce face |
|---|---|
| `automat_bauturi/automat_bauturi.cpp`, `.h` | automatul (functia de top HLS `automat_bauturi`) |
| `automat_bauturi/automat_bauturi_tb.cpp` | testbench C: scenariul demo + test exhaustiv |
| `automat_bauturi/hls_config.cfg`, `vitis-comp.json` | componenta pentru Vitis 2025.2 |
| `run_hls.tcl` | fluxul HLS pentru Vitis HLS 2023.1 (ceas 10 ns) |
| `fpga/automat_top.v` | top-ul de placa: sincronizare, filtru de monede, reset, LED-uri |
| `fpga/automat_top_tb.v` | testbench Vivado pentru tot designul de placa |
| `fpga/nexys_a7.xdc` | pinii (verificati cu `Nexys-A7-100T-Master.xdc` de la Digilent) |
| `create_project.tcl` | creeaza proiectul Vivado (ruleaza si HLS, daca e nevoie) |

## Pinii
| Pe placa | Pin | Semnal | Ce reprezinta |
|---|---|---|---|
| SW0 (primul switch din dreapta) | J15 | `B1` | moneda de 5 lei (sus = introdusa) |
| SW1 (al doilea din dreapta) | L16 | `B2` | moneda de 10 lei (sus = introdusa) |
| LD0 (deasupra SW0) | H17 | `ESB` | iese Coca-Cola |
| LD1 (deasupra SW1) | K15 | `EB1` | rest 2 lei |
| LD2 (deasupra SW2) | J13 | `EB2` | rest 7 lei |
| BTNC (butonul din mijloc) | N17 | `rst` | reset: cat timp e apasat, automatul sta in S0 |
| ceasul placii | E3 | `CLK100MHZ` | 100 MHz |

## Automatul (Moore)
Iesirile depind **numai de stare**. Starea urmatoare depinde de stare si de intrari.

| Stare | Cod | B1B2 = 00 | B1B2 = 01 | B1B2 = 10 | B1B2 = 11 | ESB EB1 EB2 |
|---|---|---|---|---|---|---|
| S0 - asteptare | 00 | S0 | S2 | S1 | **S0** | 0 0 0 |
| S1 - 5 lei | 01 | S0 | S1 | S1 | S1 | 1 1 0 |
| S2 - 10 lei | 10 | S0 | S2 | S2 | S2 | 1 0 1 |

- Din asteptare se pleaca doar cand e introdusa **exact o moneda**. Cu ambele deodata (11) nu se intampla nimic.
- In S1 / S2 automatul ramane cat timp un switch e sus si revine in S0 cand cobori ambele switch-uri.
- `rst = 1` (BTNC) -> starea urmatoare este S0, din orice stare.
- Codul 11 nu este folosit. Daca automatul ar ajunge acolo, revine in S0.

## Ce e diferit fata de o varianta simpla (si de ce)
1. **Resetul chiar reseteaza automatul.** `rst` este intrare a functiei C, deci HLS il leaga de registrul de
   stare. Resetul implicit al HLS (`ap_rst`) reseteaza doar logica de control, nu starea.
2. **Filtru de "moneda stabila" in top (0,25 s).** La 100 MHz, doua switch-uri ridicate "in acelasi timp"
   ajung oricum la cateva milisecunde unul dupa altul. Fara filtru, automatul ar vedea intai un singur switch
   si ar da cola pentru el. Cu filtrul, ambele ajung la automat deodata (11), deci nu se da nimic. Tot filtrul
   elimina si vibratiile contactelor. Efect vizibil: LED-urile se aprind la ~0,25 s dupa ce urci switch-ul.
3. **Iesiri cu `ap_vld`, protocol `ap_ctrl_hs`.** Top-ul tine `ap_start = 1` (un pas dupa altul) si
   actualizeaza LED-urile la `ap_done`. LED-urile sunt corecte oricare ar fi latenta generata de HLS
   (versiuni diferite de Vitis pot genera latente diferite).
4. Switch-urile si butonul trec printr-un sincronizator cu 2 bistabile. Exista si reset la pornire.

## Demo pe placa (~2 minute)
Inainte: placa e programata si **toate switch-urile sunt jos**. Dupa ce urci sau cobori un switch,
LED-urile se schimba dupa ~0,25 s (filtrul de monede).

| Pas | Ce faci | Ce se vede | Ce spui |
|---|---|---|---|
| 1 | nimic | toate LED-urile stinse | "Automatul e in S0, asteptare. Nu s-a introdus nicio moneda." |
| 2 | urci **SW0** | LD0 + LD1 | "Am introdus 5 lei. Starea S1: cola (LD0) si rest 2 lei (LD1), pentru ca 5 - 3 = 2." |
| 3 | cobori SW0 | stinse | "Clientul a luat cola si restul. Automatul revine in S0." |
| 4 | urci **SW1** | LD0 + LD2 | "Am introdus 10 lei. Starea S2: cola (LD0) si rest 7 lei (LD2), pentru ca 10 - 3 = 7." |
| 5 | cobori SW1 | stinse | "Revine in asteptare." |
| 6 - **PASUL LIMITA** | urci **SW0 si SW1 in acelasi timp** | raman **stinse** | vezi mai jos |
| 7 | cobori ambele **deodata** | stinse | "Revine in asteptare." |
| 8 (optional) | urci SW0, apoi tii apasat **BTNC** | LD0 + LD1, apoi stinse cat tii BTNC | "BTNC e resetul: automatul e adus in S0. Cand il eliberez, moneda de 5 lei e inca introdusa, deci da din nou cola si rest 2 lei." Apoi cobori SW0. |

### Pasul limita - ce ii spuneti lui Rares Ifrim
> "Nu merge sa introduci in acelasi timp si moneda de 5 lei si pe cea de 10 lei. Automatul accepta o singura
> moneda o data. Doua monede deodata sunt o intrare invalida (B1B2 = 11), de aceea nu se face nimic: automatul
> ramane in S0, asteptare, si nu da nici cola, nici rest."

Sfaturi pentru pasul limita:
- Urca ambele switch-uri **deodata** (cu doua degete). Automatul le considera "in acelasi timp" daca sunt
  ridicate la mai putin de 0,25 s unul de altul.
- Daca un switch e urcat clar inaintea celuilalt, automatul a acceptat deja prima moneda si da cola pentru ea.
  A doua moneda nu mai schimba nimic. Este comportamentul corect.
- La pasul 7 coboara-le tot deodata. Daca ramane sus doar SW0 (sau doar SW1), automatul vede o singura moneda
  si da cola pentru ea.

### Intrebari posibile
- **De ce e Moore?** LED-urile se calculeaza numai din registrul de stare (in C: iesirile se scriu din `stare`,
  inainte de a calcula starea urmatoare). La Mealy, iesirile ar depinde direct si de intrari.
- **De ce switch-uri si nu butoane?** Un switch tine moneda "introdusa" cat timp e sus, deci rezultatul se vede
  pe LED-uri. Cu un buton, LED-urile s-ar aprinde doar cat il tii apasat.
- **De ce nu se aduna monedele?** Ambele monede (5 si 10 lei) valoreaza mai mult decat cola (3 lei), deci una
  singura ajunge.
- **Ce face `.xdc`?** Leaga fiecare semnal din cod de un pin fizic (ex. `SW[0]` -> J15) si defineste ceasul
  de 100 MHz pe E3.
- **De unde vine Verilog-ul automatului?** E generat de Vitis HLS din functia C++ `automat_bauturi`.
  `static stare_t stare` devine registrul de stare (2 bistabile).
- **De ce apar LED-urile cu o mica intarziere?** Din cauza filtrului de 0,25 s, care asteapta ca monedele sa fie
  stabile. Fara el, pasul limita nu ar functiona pe placa.

## Verificari facute
- **C Simulation (testbench-ul din repo), compilat local cu g++ si clang++, si cu AddressSanitizer/UBSan:**
  25 de pasi ai scenariului demo, cu iesirile scrise de mana, si **toate** secventele de intrari (rst, B1, B2)
  de lungime 1..6. In total 299 592 secvente si 2 054 377 verificari, toate cele 24 de tranzitii acoperite:
  `TEST PASSED`.
- **Testbench-ul C prinde greselile:** 13 variante gresite ale automatului (prioritate la 11, Mealy, reset
  ignorat, iesiri inversate, iesire nescrisa etc.) au picat toate testul. Singura care trece modifica ramura
  pentru codul 11, la care nu se poate ajunge.
- **Testbench-ul Vivado, rulat local cu Verilator**, cu top-ul din repo si un model al modulului HLS cu latenta
  0, 1, 2, 3, 7 si 20 de tacte (iesirile au valori gresite cand `ap_vld = 0`): 4841 segmente si 353 582
  verificari pe varianta, 0 erori, `TEST PASSED` la toate.
- **Pinii** sunt verificati pin cu pin fata de `Nexys-A7-100T-Master.xdc` de la Digilent.
- **Nu am putut rula local:** Vitis HLS (sinteza reala) si Vivado. De aceea simularea din pasul 3 este
  recomandata: ea ruleaza acelasi testbench cu RTL-ul generat de HLS pe calculatorul tau.

Avertismente normale in Vivado, pe care le poti ignora: porturile nefolosite `ap_idle`, `ap_ready`.
