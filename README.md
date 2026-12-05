# Mesin Tiket Digital untuk Zybo Z7-10

Sistem ini mengimplementasikan mesin tiket digital berbasis FPGA pada board Zybo Z7-10 dengan harga satu tiket sebesar **6 unit**. Logika perangkat keras menerima masukan nilai uang 1, 2, dan 5 unit melalui tombol fisik, mengelola status transaksi menggunakan Finite State Machine, serta menampilkan saldo, kembalian, dan status transaksi melalui LED biner dan LED RGB.

Buat jalanin file proyeknya, buka vivado terus pilih tcl console (ada di dalam menu window) lalu ketik "source {C:/PSD/FINPRO-PSD-KEL5-main/buat_proyek.tcl}" ganti lokasi file sesuai lokasi file lokal.

## 1. Ringkasan File

| File | Fungsi |
|---|---|
| `rtl/input_filter.vhd` | Sinkronisasi dua tahap, debouncing tombol dan switch, serta deteksi tepi naik menjadi pulsa satu siklus clock. |
| `rtl/ticket_machine.vhd` | Logika inti FSM transaksi, perhitungan saldo, validasi harga tiket, kembalian, pembatalan, dan reset. |
| `rtl/ticket_top.vhd` | Modul top-level yang menghubungkan filter input, mesin transaksi, pin fisik board, dan pengendali PWM LED RGB. |
| `constraints/zybo_z7_10.xdc` | Pemetaan port VHDL top-level ke pin fisik Zybo Z7-10. |
| `sim/tb_ticket_top.vhd` | Testbench otomatis untuk memverifikasi perilaku debouncer, FSM transaksi, dan duty cycle PWM. |
| `buat_proyek.tcl` | Skrip otomatisasi pembuatan proyek Vivado dan penambahan seluruh file sumber. |

## 2. Arsitektur dan Fungsi Kode

### Filter Input dan Debouncer (`rtl/input_filter.vhd`)

Modul ini mengolah sinyal eksternal dari tombol dan switch agar bebas dari noise mekanis serta aman terhadap domain clock internal.

- **Sinkronisasi dua tahap:** Sinyal `raw_input` dilewatkan melalui dua register beruntun, yaitu `sync_first` dan `sync_second`, yang diberi atribut `ASYNC_REG = "TRUE"` untuk mencegah metastabilitas.
- **Debouncing:** Pencacah `count` menghitung durasi kestabilan sinyal. Output `clean` hanya diperbarui apabila sinyal masukan bertahan pada nilai yang berbeda selama `STABLE_CYCLES` siklus clock secara terus-menerus, dengan nilai default `1_250_000` siklus atau 10 ms pada frekuensi 125 MHz.
- **Deteksi tepi naik:** Sinyal `rise_pulse` dibentuk dari operasi `clean and not previous`. Mekanisme ini memastikan satu kali penekanan tombol yang ditahan lama tetap menghasilkan tepat satu pulsa selebar satu siklus clock, sedangkan output `stable` menyediakan level logika yang sudah stabil untuk switch.

### Logika Inti Transaksi (`rtl/ticket_machine.vhd`)

Modul ini menyimpan logika bisnis mesin tiket menggunakan Finite State Machine dengan tiga state utama, yaitu `COLLECTING`, `TICKET_SHOWN`, dan `REFUND_SHOWN`. Konstanta harga tiket ditetapkan pada `TICKET_PRICE = 6` dengan kapasitas saldo maksimum `MAX_AMOUNT = 10`.

- **Reset sinkron:** Saat `reset_active` bernilai `'1'`, seluruh register internal dikembalikan ke kondisi awal: state kembali ke `COLLECTING`, sementara `credit`, `result_amount`, dan `low_credit` dinolkan.
- **State `COLLECTING`:**
  - Penambahan saldo dari `button_pulse` hanya diproses jika `credit < 6`. Nilai `"0001"` menambah 1 unit, `"0010"` menambah 2 unit, dan `"0100"` menambah 5 unit, sekaligus mereset tanda `low_credit`.
  - Penekanan tombol beli pada `"1000"` membandingkan `credit` dengan `TICKET_PRICE`. Jika saldo mencukupi, kembalian `credit - 6` disimpan ke `result_amount`, saldo dikosongkan, dan state berpindah ke `TICKET_SHOWN`. Jika kurang, indikator `low_credit` diaktifkan tanpa menghapus saldo.
  - Aktivasi `cancel_active` memindahkan seluruh `credit` ke `result_amount`, mengosongkan saldo, dan memindahkan state ke `REFUND_SHOWN`.
- **State `TICKET_SHOWN` dan `REFUND_SHOWN`:** Mesin menahan nilai kembalian atau pengembalian dana pada output hingga tombol beli ditekan kembali saat `cancel_active` bernilai `'0'`, lalu mengosongkan `result_amount` dan kembali ke `COLLECTING`.
- **Pemetaan output:** Port `amount_led` menampilkan nilai `credit` selama di state `COLLECTING` dan beralih menampilkan `result_amount` di state lainnya. Sinyal `refunded`, `ticket_issued`, dan `insufficient` masing-masing aktif sesuai state dan status kekurangan saldo.

### Integrasi Top-Level dan PWM (`rtl/ticket_top.vhd`)

Modul ini menghubungkan logika internal ke pin fisik Zybo Z7-10 serta mengatur kecerahan LED RGB.

- **Instansiasi filter tombol dan switch:** Sebanyak empat instansiasi `input_filter` dibangkitkan dengan blok `for ... generate` untuk `btn(3 downto 0)` dengan mengambil output `rise_pulse`. Dua instansiasi tambahan digunakan untuk `sw(0)` sebagai `cancel_active` dan `sw(3)` sebagai `reset_active` dengan mengambil output `stable`.
- **Koneksi ke mesin transaksi:** Seluruh sinyal yang telah difilter diteruskan ke instansiasi `ticket_machine`, lalu status transaksi diarahkan ke sinyal `red_status`, `green_status`, dan `blue_status`.
- **Modulasi PWM untuk LED RGB:** Pencacah `pwm_count` selebar `PWM_BITS` dengan nilai default 14 bit terus bertambah setiap siklus `sysclk`. Sinyal `pwm_on` hanya bernilai `'1'` saat dua bit teratas pencacah bernilai `"00"`, menghasilkan duty cycle sebesar 25 persen. Operasi `and` antara status warna dan `pwm_on` menurunkan intensitas cahaya `led6_r`, `led6_g`, dan `led6_b`.

### Verifikasi Otomatis (`sim/tb_ticket_top.vhd`)

Testbench ini memverifikasi perilaku `ticket_top` secara menyeluruh pada clock 125 MHz dengan periode 8 ns. Nilai generic `DEBOUNCE_CYCLES` dan `PWM_BITS` diperkecil menjadi 4 agar waktu simulasi singkat.

- **Prosedur pengujian:** Prosedur `settle` menunggu 12 siklus clock agar sinyal melewati tahap debounce, prosedur `press` menyimulasikan penekanan dan pelepasan tombol, sedangkan prosedur `check` mengamati satu periode PWM penuh selama 16 siklus clock. Pada setiap siklus, `check` memvalidasi nilai `led`, warna `rgb`, dan memastikan jumlah sampel aktif tepat 4 dari 16 siklus untuk membuktikan duty cycle 25 persen.
- **Cakupan skenario:** Testbench mengeksekusi 18 titik pemeriksaan yang mencakup kondisi awal, penolakan pulsa glitch yang terlalu pendek, validasi tombol yang ditahan agar hanya dihitung sekali, saldo kurang, pembayaran pas, penahanan tampilan hasil sebelum konfirmasi, pembayaran berlebih dan kembalian, pengabaian koin tambahan saat saldo sudah cukup, batas maksimum saldo 10 dengan kembalian 4, pembatalan transaksi beserta pengembalian dana, hingga fungsi reset.

## 3. Pemetaan Antarmuka Hardware

| Port Fisik | Sinyal Internal | Fungsi dalam Sistem |
|---|---|---|
| `btn(0)` | `btn_pulse(0)` | Menambah saldo 1 unit saat state `COLLECTING` dan saldo di bawah 6 |
| `btn(1)` | `btn_pulse(1)` | Menambah saldo 2 unit saat state `COLLECTING` dan saldo di bawah 6 |
| `btn(2)` | `btn_pulse(2)` | Menambah saldo 5 unit saat state `COLLECTING` dan saldo di bawah 6 |
| `btn(3)` | `btn_pulse(3)` | Memproses pembelian tiket atau melanjutkan ke transaksi baru |
| `sw(0)` | `cancel_active` | Membatalkan transaksi dan memindahkan saldo ke nilai refund |
| `sw(3)` | `reset_active` | Mereset FSM, saldo, dan seluruh indikator secara sinkron |
| `led(3 downto 0)` | `amount_led` | Menampilkan saldo atau nominal kembalian/refund dalam biner 4-bit |
| `led6_r`, `led6_g`, `led6_b` | `red/green/blue_status` | Merah untuk batal, hijau untuk tiket terbit, biru untuk saldo kurang |

## 4. Referensi

- [Digilent Zybo Z7 Master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Zybo-Z7-Master.xdc)
- [Digilent Zybo Z7 Reference Manual](https://digilent.com/reference/_media/reference/programmable-logic/zybo-z7/zybo-z7_rm.pdf)
- [AMD Vivado Logic Simulation](https://docs.amd.com/r/en-US/ug900-vivado-logic-simulation/Simulation-Toolbar)
- [AMD Vivado Hardware Manager](https://docs.amd.com/r/en-US/ug908-vivado-programming-debugging/Opening-Hardware-Target-Connections)
