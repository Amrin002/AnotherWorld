# STORY BIBLE — Project Another World: *Aetheria*

**Versi:** v1.0 (Resmi — Tiket `ST-001`, Fase 17)  
**Tagline:** *"A New World, A New Life, An Unknown Destiny."*  
**Premis Inti:** **"Dunia yang Tidak Mengingat Masa Lalunya."**  
**Audiens Dokumen:** Developer, Penulis Dialog, Quest Designer, & AI Coding Agent.

---

## 1. Pilar Narasi & Keputusan Final (Terkunci)

Seluruh cerita, dialog NPC, quest, dan event *Project Another World* wajib mematuhi 6 pilar berikut:

| Aspek | Keputusan Final | Panduan Penerapan |
| :--- | :--- | :--- |
| **Nuansa Cerita** | **Balanced** | Keseharian desa (*Greenvale Village*) terasa hangat, damai, dan akrab; konflik faksi dan pertarungan besar muncul bertahap saat pemain menjelajah lebih jauh. |
| **Kedalaman Misteri** | **Ringan** | Fenomena *World Echo* & sejarah *Aetheria* hadir sebagai penemuan bertahap dan cerita sampingan yang mengundang rasa penasaran tanpa membebani pemain yang ingin santai bertani/berpetualang. |
| **Sistem Ending** | **Multiple Endings + Secret Ending** | 3 jalur akhir utama berdasarkan keputusan pemain di *Arc 4–5*, ditambah **1 Secret Ending** bagi pemain yang melengkapi fragmen *World Echo*, persahabatan warga, & Lantai 15 *Ancient Depths*. |
| **Peran Romance** | **Tidak Ada Romance** | Seluruh relasi berfokus pada **Persahabatan Warga Desa (Friendship Lv. 1–5)** dan **Ikatan Co-op 2 Pengembara** yang saling menguatkan. |
| **Format Protagonis** | **2 Pemain Co-op** *(Solo-Friendly)* | Cerita memandang pemain sebagai **"Dua Jiwa Pengembara"** yang membangun rumah bersama. Jika bermain solo, dialog tetap alami dan rekan digambarkan sedang menjaga atau menyusul. |
| **Sistem Gameplay** | **Real-Time Action RPG + Life Sim** | Combat tetap **Real-Time Action RPG** langsung di peta. Minim cutscene paksa — cerita disampaikan melalui dialog interaktif, objek dunia, Buku Misi & Lore, dan progres dungeon. |

---

## 2. Kosmos Dunia *Aetheria* & Fenomena *World Echo*

### 2.1 Kondisi Dunia Saat Permainan Dimulai
Pemain terbangun di **Greenvale Village**, sebuah desa lembah yang subur di wilayah perbatasan **Aetheria**. Sekilas, *Aetheria* adalah dunia fantasi yang tenang: kebun menghasilkan panen, sungai mengalir jernih, pedagang lalu-lalang dari kota kerajaan di utara, dan monster hanya berkeliaran di luar batas desa.

Namun perlahan, pemain menemukan kejanggalan-kejanggalan kecil:
1. **Ingatan yang Terpotong:** Warga mengingat tradisi desa (seperti menghormati air mancur alun-alun atau tidak menambang melewati gerbang tua), tetapi tidak ada satu pun yang ingat *kapan* atau *mengapa* tradisi itu dimulai.
2. **Reruntuhan Tanpa Sejarah:** Prasasti di *Whispering Forest* dan 15 lantai *Ancient Depths* tidak tercatat di kronik Kerajaan mana pun.
3. **Rasa Pernah Bertemu (*Deja Vu* Hangat):** Beberapa warga tua (*Tetua Sari*, *Kakek Darto*) sesekali merasa wajah atau cara melangkah kalian terasa familier—padahal kalian baru saja tiba.
4. **Fenomena *World Echo*:** Kadang udara di sekitar situs kuno bergetar lembut dan memunculkan kilau biru-emas—memperdengarkan potongan suara, tawa, atau pesan singkat dari masa lalu *Aetheria*.

### 2.2 Kebenaran di Balik Masa Lalu *Aetheria* *(Referensi Internal Penulis — Dibuka Bertahap di Arc 3–5)*
* **Seratus Tahun Lalu (*Era Retakan*):** Sebuah gerbang antar-dunia di dasar *Ancient Depths* (Lantai 15) retak dan memicu perang antar-faksi kerajaan yang memperebutkan kekuatannya.
* **Pengorbanan Dua Pengembara Pertama:** Dua pengembara dari dunia lain—yang dahulu juga tinggal dan bertani dengan damai di *Greenvale*—bekerja sama dengan Penjaga Desa untuk menutup retakan tersebut menggunakan **Segel Lupa (*Veil of Quiet*)**. Segel itu menenangkan perang dan menyembuhkan dunia, tetapi efek sampingnya menghapus ingatan kolektif penduduk tentang era konflik dan keberadaan gerbang.
* **Mengapa *World Echo* Muncul Sekarang:** Setelah 100 tahun, segel mulai menipis. Gema kenangan lama bocor ke permukaan sebagai *World Echo*, dan gerbang kembali memanggil **dua jiwa yang sehati** (Pemain 1 & Pemain 2) ke *Greenvale*—bukan untuk berperang, melainkan untuk memilih apakah segel itu akan diperbarui, dibuka pulang, atau diselaraskan untuk selamanya.

### 2.3 Peran Naratif 5 Wilayah Aktif
| Wilayah | Kode Region | Suasana & Peran Cerita | Kaitan *World Echo* |
| :--- | :--- | :--- | :--- |
| **Greenvale Village** | `greenvale_village` | Rumah bersama, alun-alun hangat, pusat kehidupan warga & persahabatan. | Air Mancur Alun-alun menyimpan gema paling ramah—tawa pendiri desa. |
| **Whispering Forest** | `whispering_forest` | Hutan rimbun berbisik; gerbang petualangan awal menuju reruntuhan. | Prasasti Cahaya kuno yang hanya menyala saat didekati pengembara. |
| **Silverlake** | `silverlake` | Danau tenang berkilau; tempat santai memancing & refleksi kenangan. | Lonceng tua tenggelam yang kadang berbunyi lirih saat sore/malam. |
| **Ironpeak** | `ironpeak` | Pegunungan bijih & kristal; bekas jalur dagang dan tempaan kerajaan lama. | Landasan tempa kuno berukir simbol dua pedang berdampingan. |
| **Ancient Depths** | `ancient_depths` | Dungeon 15 lantai + 3 Boss; jantung misteri segel & Gerbang Antar-Dunia. | Segel Lt. 5 (*Ancient Guardian*), Sumpah Lt. 10 (*Obsidian Knight*), Gerbang Lt. 15 (*Abyssal Overlord*). |

### 2.4 Katalog 6 Fragmen *World Echo* Opsional *(Ringan & Kunci Secret Ending)*
Semua *World Echo* bersifat **opsional** (tidak memblokir pemain menamatkan game), muncul sebagai titik cahaya biru-emas lembut yang bisa diperiksa dengan `[E]` kapan saja:

| Kode Echo | Wilayah | Lokasi Visual | Kutipan Gema (*Ringkas 480p*) |
| :--- | :--- | :--- | :--- |
| `echo_greenvale_fountain` | `greenvale_village` | Dekat Air Mancur Alun-alun | *"Di batu ini kita menanam janji: desa kecil ini akan selalu menjadi rumah bagi siapa pun yang tersesat."* |
| `echo_forest_obelisk` | `whispering_forest` | Prasasti Cahaya di tengah hutan | *"Hanya dua jiwa yang melangkah bersama yang mampu mendengar bisikan hutan tanpa tersesat."* |
| `echo_silverlake_bell` | `silverlake` | Tepi Dermaga Danau | *"Saat lonceng berbunyi tiga kali, para pengembara pulang membawa ikan perak untuk makan malam bersama."* |
| `echo_ironpeak_forge` | `ironpeak` | Dekat urat kristal pegunungan | *"Besi ini ditempa bukan untuk menaklukkan, melainkan untuk melindungi kebun dan sahabat di lembah."* |
| `echo_depths_f5_seal` | `ancient_depths` (Lt. 5) | Ruang *Ancient Guardian* | *"Penjaga pertama berdiri diam agar anak-cucu Greenvale tidur nyenyak tanpa mimpi buruk perang."* |
| `echo_depths_f10_oath` | `ancient_depths` (Lt. 10) | Ruang *Obsidian Knight* | *"Jika seratus tahun lagi segel ini melemah, biarlah dua hati yang lebih hangat dari kami yang menentukan jawabannya."* |

---

## 3. Struktur 6 Babak Cerita (*Prologue – Arc 5*)

### PROLOGUE — *The Arrival* (`arc_0_prologue`)
* **Ringkasan:** Dua pengembara terbangun di *Greenvale Village* tanpa ingat bagaimana mereka melintasi gerbang. **Tetua Sari** menyambut mereka dengan tenang (sedikit terkejut karena merasakan *deja vu* hangat), sementara **Pak Budi** menunjukkan Pondok Rumah Bersama yang kebetulan telah lama kosong namun tetap terawat warga.
* **Alur Gameplay:**
  1. Tiba di *Greenvale Village*, bicara dengan Tetua Sari & Pak Budi.
  2. Mengunjungi Rumah Bersama & melihat Kebun Bersama (`4b-A`).
* **Pemicu Selesai:** Pemain pertama kali masuk desa & membuka Buku Misi (`I-004`) atau menerima misi pertama.

### ARC 1 — *A New Beginning* (`arc_1_new_beginning`)
* **Nuansa:** Hangat, santai, *slice-of-life*.
* **Ringkasan:** Pemain mulai beradaptasi dengan hidup baru di *Aetheria*—menanam dan memanen Lobak pertama untuk Pak Budi (`q1_panen_pertama`), berkenalan dengan **Bima**, **Rina**, dan **Kakek Darto**, mencoba kandang ternak, serta merasakan kilau *World Echo* pertama di Air Mancur Alun-alun.
* **Momen Kunci:**
  * Pak Budi bercanda bahwa gaya kalian mengelola kebun persis seperti cerita dongeng kakeknya tentang *"dua pengembara seratus tahun lalu"*.
  * Muncul kabar adanya cahaya biru aneh yang terlihat di balik pepohonan *Whispering Forest*.
* **Kaitan Quest:** `q1_panen_pertama` (*Panen Pertama di Greenvale*) + perkenalan 5 warga desa.

### ARC 2 — *The Forgotten Forest* (`arc_2_forgotten_forest`)
* **Nuansa:** Petualangan mulai meningkat, rasa ingin tahu tumbuh.
* **Ringkasan:** Atas permintaan **Tetua Sari**, pemain menelusuri *Whispering Forest* untuk memeriksa **Prasasti Cahaya** (`q2_prasasti_hutan`). Ukiran prasasti ternyata cocok dengan simbol di pintu masuk *Ancient Depths*. Pemain turun hingga Lantai 5 dan menghadapi **Ancient Guardian** (`q3_penjaga_lantai_5`).
* **Momen Kunci:**
  * Saat *Ancient Guardian* dikalahkan (Real-Time Action Co-op + fitur *Teleport Bantu* `1C`), ia tidak hancur dengan amarah—melainkan menunduk dan meninggalkan **Artefak Kenangan Pertama** yang menunjukkan peta menuju lantai yang lebih dalam.
  * Tetua Sari mengakui bahwa desa ini memang menyimpan potongan sejarah yang bahkan ia sendiri tidak tahu asal-usulnya.
* **Kaitan Quest:** `q2_prasasti_hutan` & `q3_penjaga_lantai_5` (sudah aktif di `quests.json`!).

### ARC 3 — *Echoes of the Past* (`arc_3_echoes_past`)
* **Nuansa:** Eksplorasi seluruh wilayah + pengungkapan misteri ringan.
* **Ringkasan:** Getaran *World Echo* mulai terasa hingga *Silverlake* dan *Ironpeak*. Dua tamu dari luar desa tiba di *Greenvale*:
  * **Arsiparis Lyra** (peneliti muda yang ceria dan penuh rasa ingin tahu dari Lingkar Arsip).
  * **Ksatria Alaric** (utusan Kerajaan Utara yang sopan namun waspada).
  Pemain menjelajah *Silverlake* (lonceng tenggelam bersama Kakek Darto), *Ironpeak* (landasan tempa kuno bersama Pak Budi), lalu menembus *Ancient Depths* Lantai 6–10 hingga menaklukkan **Obsidian Knight** (Lt. 10).
* **Momen Kunci:** Dari fragmen Lantai 10, pemain mengetahui bahwa *"kelupaan"* dunia *Aetheria* bukanlah kutukan jahat—melainkan **Segel Lupa** yang dibuat untuk menghentikan konflik besar seratus tahun lalu.
* **Quest Baru (Fase 17):** `q4_gema_danau_gunung` (*Gema di Danau & Puncak Besi*) & `q5_sumpah_lantai_10` (*Sumpah Ksatria Obsidian*).

### ARC 4 — *The Shattered Kingdom* (`arc_4_shattered_kingdom`)
* **Nuansa:** Konflik pandangan yang dewasa namun tetap hangat (tidak suram/berdarah-darah).
* **Ringkasan:** Setelah kebenaran *Segel Lupa* terungkap, perbedaan pandangan antara dua faksi muncul di Alun-alun Greenvale:
  * **Ksatria Alaric (Mahkota Utara):** Khawatir membuka seluruh ingatan sejarah akan membangkitkan perselisihan lama antar-bangsawan kerajaan. Ia meminta pemain memperkuat segel agar desa-desa seperti Greenvale tetap damai.
  * **Arsiparis Lyra (Lingkar Arsip):** Percaya menyembunyikan masa lalu hanya menunda masalah karena *World Echo* makin sering bocor. Ia meminta pemain memulihkan catatan sejarah agar generasi baru bisa belajar darinya.
  * **Tetua Sari & Warga Greenvale:** Menyerahkan kepercayaan kepada dua pengembara karena kalianlah yang telah merawat desa dan membuktikan bahwa masa depan dibangun dari kebersamaan.
* **Momen Keputusan Co-op (`world_choice_arc4`):** Kedua pemain memilih sikap dunia (`protect_seal`, `restore_history`, atau `seek_balance` jika semua *World Echo* & persahabatan warga mencukupi).
* **Quest Baru (Fase 17):** `q6_persimpangan_aetheria` (*Persimpangan Aetheria*).

### ARC 5 — *The Truth Beyond Worlds* (`arc_5_truth_beyond`)
* **Nuansa:** Klimaks epik & penuh haru hangat.
* **Ringkasan:** Kedua pengembara menembus *Ancient Depths* Lantai 11–15 dan menghadapi **Abyssal Overlord** (Lt. 15)—bukan raja iblis murni, melainkan pusaran gema ketakutan perang masa lalu yang terperangkap di depan **Gerbang Antar-Dunia**.
* **Kebenaran Akhir:** Setelah *Abyssal Overlord* ditenangkan, Gerbang Antar-Dunia menyala lembut. Terungkap bahwa pemain benar-benar baru pertama kali datang—tetapi ikatan persahabatan mereka mencerminkan kehangatan dua pengembara seratus tahun lalu, itulah sebabnya *World Echo* dan warga Greenvale langsung merasa akrab dengan mereka.
* **Penyelesaian:** Pemain menentukan pilihan akhir di depan Gerbang Antar-Dunia, memicu **Epilog Ending** (tetap bisa lanjut bermain bebas *post-game* di rumah & kebun bersama!).
* **Quest Baru (Fase 17):** `q7_gerbang_dunia` (*Kebenaran di Balik Gerbang*).

---

## 4. Profil Lengkap Warga Desa & Tokoh Faksi

### 4.1 Lima Warga Inti *Greenvale Village*

#### 1. Tetua Sari (`npc_tetua_sari`) — *Penjaga Desa & Arsip Tua*
* **Kepribadian:** Lembut, bijaksana, penuh perhatian seperti nenek penyayang, kadang sedikit pelupa soal hal kecil tapi tajam soal perasaan orang.
* **Latar Belakang:** Menjaga Greenvale sejak muda. Ia mewarisi kunci pondok arsip dari gurunya, meski sebagian besar halaman buku tua di pondoknya telah memudar secara misterius.
* **Rutinitas Harian:**
  * *Pagi:* Menyiram bunga di depan Pondok Tetua Sari (utara).
  * *Siang:* Berjalan santai ke dekat Air Mancur Alun-alun menyapa warga.
  * *Sore:* Duduk di bangku utara alun-alun membaca gulungan tua.
  * *Malam:* Kembali ke depan pondoknya ditemani pendar lentera hangat.
* **Relasi NPC:** Sangat menyayangi **Rina** & **Bima** seperti cucu sendiri; sering bertukar teh sore dengan **Kakek Darto**; mengandalkan **Pak Budi** untuk kabar dari luar lembah.
* **Item Favorit (Persahabatan):** `turnip_soup` (Sup Lobak), `wild_herb_leaf` (Daun Herbal).
* **Contoh Dialog Dinamis:**
  * *Pagi:* *"Pagi yang cerah! Suara air mancur hari ini terasa menenangkan, ya?"*
  * *Hujan:* *"Hujan turun lembut—kalian tak perlu repot menyiram kebun hari ini, istirahatlah sejenak."*
  * *Arc 3+:* *"Luka masa lalu tak harus menakutkan, Nak, selama kita punya teman di samping kita."*
* **Quest Pribadi:**
  * *Lv. 2 — "Teh Herbal untuk Tetua":* Bawakan 2 Daun Herbal dari *Whispering Forest* → membuka cerita masa muda Tetua Sari.
  * *Lv. 4 — "Halaman yang Memudar":* Periksa Air Mancur & Prasasti Hutan → memberi resep/hadiah ramuan pemulih & bonus EXP.
* **Rahasia (Lv. 5):** Tetua Sari masih menyimpan liontin kayu bergambar **dua tunas lobak**—peninggalan dua pengembara seratus tahun lalu yang dulu pernah menolong nenek buyutnya.

#### 2. Pak Budi (`npc_pak_budi`) — *Pedagang Desa & Mantan Pengelana*
* **Kepribadian:** Ceria, ramah, sedikit cerewet soal harga bagus, sangat loyal pada warga Greenvale.
* **Latar Belakang:** Pernah 15 tahun menjadi pedagang keliling antara *Ironpeak* dan Ibu Kota Kerajaan sebelum memutuskan menetap di Greenvale karena jatuh hati pada ketenangan desanya.
* **Rutinitas Harian:**
  * *Pagi:* Merapikan peti & stok barang di depan Toko Desa.
  * *Siang:* Melayani pelanggan di konter toko.
  * *Sore:* Mengecek kualitas hasil kebun bersama **Bima** atau mengobrol di alun-alun.
  * *Malam:* Menghitung buku kas di bawah lampu toko.
* **Relasi NPC:** Sahabat lama **Kakek Darto**; mitra bisnis hasil panen **Bima** & hasil ternak **Rina**; menghormati **Tetua Sari**.
* **Item Favorit:** `iron_ore` (Bijih Besi), `grilled_silver_fish` (Ikan Bakar), `turnip` (Lobak Panen).
* **Contoh Dialog Dinamis:**
  * *Pagi:* *"Stok bibit baru sampai! Hari yang tepat untuk memperbesar Kas Rumah!"*
  * *Malam:* *"Hari yang produktif! Jangan lupa simpan barang berharga di Gudang Bersama ya."*
* **Quest Pribadi:**
  * *Lv. 2 — "Rute Dagang Ironpeak":* Bawakan 3 Bijih Besi dari *Ironpeak* → Pak Budi menceritakan jalur kerajaan lama.
  * *Lv. 4 — "Lentera Pasar Desa":* Sumbang hasil panen/ternak → diskon ramah & hadiah Gold tambahan.
* **Rahasia (Lv. 5):** Pak Budi sebenarnya pergi dari kota karena melihat para pejabat kerajaan diam-diam menyembunyikan catatan tentang retakan *Ancient Depths*; ia tinggal di Greenvale untuk ikut menjaga desa tetap aman.

#### 3. Bima (`npc_bima`) — *Penjaga Kebun & Pecinta Tanaman*
* **Kepribadian:** Tenang, telaten, agak pemalu di awal tapi sangat antusias jika membicarakan tanah, bibit, dan lebah madu.
* **Latar Belakang:** Besar di Greenvale; ia yang merawat pagar kebun dan sarang lebah desa agar tanah lembah selalu subur bahkan saat musim berubah.
* **Rutinitas Harian:**
  * *Pagi:* Mengecek pagar Kebun Bersama & sarang lebah di timur laut.
  * *Siang:* Merawat petak tanah dan menyapa pemain yang lewat kebun.
  * *Sore:* Mengantar contoh hasil panen ke Toko **Pak Budi**.
  * *Malam:* Bersantai dekat bangku alun-alun memandangi kunang-kunang.
* **Relasi NPC:** Kakak sepupu/rekan kerja akrab **Rina** (sering tukar jerami & pupuk); rutin berdiskusi dengan **Pak Budi**.
* **Item Favorit:** `turnip` (Lobak Panen), `oak_wood` (Kayu Ek), `turnip_seed` (Bibit Lobak).
* **Quest Pribadi:**
  * *Lv. 2 — "Pagar Kokoh untuk Kebun":* Bawakan 3 Kayu Ek → Bima mengajarkan tips percepatan kebun.
  * *Lv. 4 — "Mekar Saat Gema":* Amati bunga dekat kebun saat *World Echo* → membuka bonus bibit/hadiah.
* **Rahasia (Lv. 5):** Bima menemukan bahwa tanah Kebun Bersama bisa menumbuhkan tanaman bahkan saat kedua pemiliknya pergi (*offline farming*) karena akar pohon kuno di bawah Greenvale masih menyimpan energi *World Echo* yang hangat!

#### 4. Rina (`npc_rina`) — *Perawat Ternak yang Energik*
* **Kepribadian:** Ceria, cepat akrab, penuh semangat, dan menamai setiap ayam, domba, serta sapi dengan nama lucu.
* **Latar Belakang:** Datang dari desa peternak sebelah barat untuk membantu menghidupkan kembali padang rumput Greenvale.
* **Rutinitas Harian:**
  * *Pagi:* Memberi jerami di depan Kandang Ternak (barat daya).
  * *Siang:* Mengawasi ayam & domba yang berjalan ke sekitar alun-alun.
  * *Sore:* Membawa susu & wol ke dekat rumah warga / toko.
  * *Malam:* Memastikan pintu kandang tertutup rapi sebelum beristirahat.
* **Relasi NPC:** Akrab dengan **Bima**; sering membawakan susu hangat untuk **Tetua Sari**; senang mendengar cerita memancing **Kakek Darto**.
* **Item Favorit:** `animal_feed` (Pakan Ternak), `milk` (Susu Sapi), `egg` (Telur Segar).
* **Quest Pribadi:**
  * *Lv. 2 — "Pakan untuk Si Koko":* Beri makan ternak & bawakan 2 Pakan Ternak → hadiah Gold & persahabatan naik cepat.
  * *Lv. 4 — "Lonceng Kandang Tenang":* Kumpulkan 2 Wol Domba → Rina membuat alas hangat untuk ternak desa.
* **Rahasia (Lv. 5):** Hewan-hewan ternak Rina tidak pernah takut pada *World Echo*—malah selalu menghadap ke arah *Whispering Forest* sambil tenang, seolah mengenali suara lembut penjaga kuno.

#### 5. Kakek Darto (`npc_kakek_darto`) — *Pemancing Sungai & Pencerita Santai*
* **Kepribadian:** Santai, humoris, suka memancing walau ikannya kadang lolos, pandai menenangkan suasana.
* **Latar Belakang:** Mantan tukang perahu di *Silverlake* yang kini menikmati masa tua di tepi sungai tenggara Greenvale bersama perahu kayunya.
* **Rutinitas Harian:**
  * *Pagi:* Merapikan pancing dan perahu di Dermaga Sungai (tenggara).
  * *Siang:* Memancing santai di tepi sungai desa.
  * *Sore:* Menyalakan Api Unggun Perkemahan dan memanggang ikan.
  * *Malam:* Duduk hangat di depan api unggun berbagi dongeng desa.
* **Relasi NPC:** Kawan lama **Pak Budi** & **Tetua Sari**; sering memberi ikan untuk makan malam **Bima** & **Rina**.
* **Item Favorit:** `silver_fish` (Ikan Perak), `grilled_silver_fish` (Ikan Bakar).
* **Quest Pribadi:**
  * *Lv. 2 — "Ikan Perak Silverlake":* Tangkap & bawakan 1 Ikan Perak dari *Silverlake* → Kakek Darto berbagi kisah dermaga lama.
  * *Lv. 4 — "Suara dari Dasar Danau":* Periksa *World Echo* di dermaga *Silverlake* → membuka rahasia lonceng tenggelam.
* **Rahasia (Lv. 5):** Saat masih muda, Kakek Darto pernah melihat cahaya gerbang di bawah air *Silverlake* dan memungut sepotong ukiran batu—yang ternyata merupakan petunjuk awal arah menuju Lantai 10 *Ancient Depths*.

---

### 4.2 Dua Tokoh Faksi Baru *(Hadir Mulai Arc 3–4)*

#### 6. Ksatria Alaric (`npc_alaric`) — *Utusan Mahkota Utara*
* **Kepribadian:** Tegas, sopan, terhormat, mengutamakan keselamatan rakyat kecil.
* **Pandangan:** Meyakini *Segel Lupa* adalah perisai terbaik agar konflik lama kerajaan tidak pecah kembali. Ia menghargai usaha pemain melindungi Greenvale dan tidak pernah bersikap jahat—hanya berbeda prinsip dengan Lyra.

#### 7. Arsiparis Lyra (`npc_lyra`) — *Peneliti Lingkar Arsip*
* **Kepribadian:** Antusias, cerdas, agak ceroboh dengan tumpukan kertasnya, sangat kagum pada artefak *World Echo*.
* **Pandangan:** Meyakini bahwa *Aetheria* hanya bisa benar-benar sembuh jika penduduknya memahami sejarah mereka sendiri dengan jujur.

### 4.3 Matriks Relasi Antar-Warga
```text
             [Tetua Sari] ◄── teh sore & kenangan lama ──► [Kakek Darto]
              ▲        ▲                                         ▲
     bimbingan│        │susu hangat                              │kawan dagang
              ▼        ▼                                         ▼
           [Bima] ◄──► [Rina] ◄──── pasokan panen & ternak ──► [Pak Budi]
                                                                 ▲
                                   kabar kota & faksi (Arc 3–4) ─┴──► [Alaric & Lyra]
```

---

## 5. Sistem Persahabatan NPC (*Friendship Lv. 1–5 — Tanpa Romance*)

| Level | Gelar Hubungan | Poin Dibutuhkan | Manfaat & Pembukaan Cerita |
| :---: | :--- | :---: | :--- |
| **Lv. 1** | Kenalan Baru | 0 | Dialog harian standar sesuai waktu & cuaca. |
| **Lv. 2** | Tetangga Akrab | 30 | Membuka **Quest Pribadi 1** & balon obrolan lebih hangat. |
| **Lv. 3** | Kawan Desa | 75 | Dialog kontekstual khusus tentang *Arc* & *World Echo* + hadiah kecil berkala. |
| **Lv. 4** | Sahabat Dekat | 140 | Membuka **Quest Pribadi 2** & manfaat praktis (tips/buff/bonus desa). |
| **Lv. 5** | **Sahabat Sejati** | 220 | Membuka **Rahasia Pribadi NPC** di Kartu Warga + syarat **Secret Ending**. |

**Cara Menambah Poin Persahabatan (Santai & Tanpa Grind Berat):**
* Ngobrol harian (`+5` poin, maks 1× per hari in-game).
* Memberi item biasa (`+8` poin) atau **Item Favorit** (`+20` poin, maks 1× per hari in-game).
* Menyelesaikan Quest Pribadi NPC (`+35` poin).

---

## 6. Sistem Pilihan Co-op & 4 Jalur Ending

### Mekanik Keputusan Bersama (2 Pemain Co-op)
Pada titik penentuan di **Arc 4** (*Alun-alun Greenvale*) dan **Arc 5** (*Gerbang Lantai 15*):
* Setiap pemain memilih preferensinya melalui panel keputusan bergaya perkamen.
* Jika kedua pemain memilih jalur yang sama, keputusan langsung terkunci dengan bonus dialog kompak!
* Jika berbeda (atau bermain solo), pemilik dunia (*World Owner*) atau hasil musyawarah akhir dapat mengonfirmasi pilihan akhir sebelum epilog diputar.
* **Post-Game Bebas:** Setelah menyaksikan epilog, kedua pemain otomatis kembali ke *Greenvale Village* dengan seluruh rumah, kebun, ternak, dan dungeon tetap utuh beserta gelar/badge Ending di Buku Cerita.

### Matriks Syarat 3 Ending Utama + 1 Secret Ending
| Kode Ending | Nama Ending | Syarat Pemicu | Inti Epilog |
| :--- | :--- | :--- | :--- |
| `ending_a_dawn` | **Ending A: Penjaga Fajar Baru** | Selesaikan Arc 5 + pilih menjaga segel/menetap (*mendukung ketenangan ala Alaric & warga*). | Kedua pengembara resmi menjadi Penjaga Greenvale; segel diperbarui dengan hangat, desa tumbuh makmur sepanjang musim. |
| `ending_b_home` | **Ending B: Jalan Pulang** | Selesaikan Arc 5 + pilih membuka Gerbang Antar-Dunia untuk pulang. | Perpisahan penuh haru & syukur di Alun-alun Greenvale; warga berjanji menjaga rumah kalian jika suatu hari kalian kembali. |
| `ending_c_chronicle` | **Ending C: Ingatan yang Pulih** | Selesaikan Arc 5 + pilih memulihkan sejarah (*mendukung keterbukaan ala Lyra*). | Catatan sejarah *Aetheria* kembali utuh tanpa perang; Kerajaan Utara & Greenvale menandatangani Piagam Persahabatan Baru. |
| `ending_s_true_echo` | **Secret Ending: Gema Dua Jiwa** | Selesaikan Arc 5 (kalahkan *Abyssal Overlord* Lt. 15) **+** kumpulkan **6/6 Fragmen *World Echo*** **+** capai **Friendship Lv. 5** pada minimal **3 warga inti Greenvale**. | Gerbang Antar-Dunia tidak perlu ditutup ataupun menghancurkan segel—ia berubah menjadi **Jembatan Gema Permanen**. Kedua pengembara bisa melangkah bebas antara dunia asal dan rumah bersama mereka di Greenvale, sementara *Aetheria* mengingat masa lalunya dengan damai! |

---

## 7. Pedoman Teknis untuk Penulis Dialog & AI Coding Agent

1. **Panjang Teks Ramah Resolusi `480×270`:**
   * Balon obrolan mini NPC: maks **36 karakter** (1–2 baris pendek).
   * Balon dialog di modal perkamen (`ShopModal`, `QuestLogModal`, `NpcProfileModal`): maks **2–3 baris** (~90 karakter).
   * Dialog lengkap di `DialogueBox`: maks **3–4 kalimat ringkas** per halaman agar nyaman dibaca di HP maupun PC.
2. **Konvensi Kode Data Server (`server/config/`):**
   * Arc: `arc_0_prologue` s/d `arc_5_truth_beyond`
   * Quest Utama: `q1_panen_pertama` s/d `q7_gerbang_dunia`
   * NPC: `npc_tetua_sari`, `npc_pak_budi`, `npc_bima`, `npc_rina`, `npc_kakek_darto`, `npc_alaric`, `npc_lyra`
   * World Echo: `echo_greenvale_fountain`, `echo_forest_obelisk`, `echo_silverlake_bell`, `echo_ironpeak_forge`, `echo_depths_f5_seal`, `echo_depths_f10_oath`
   * Ending: `ending_a_dawn`, `ending_b_home`, `ending_c_chronicle`, `ending_s_true_echo`
3. **Keterkaitan Tiket Implementasi Fase 17:**
   * `ST-001` *(Dokumen ini)* → Pedoman utama seluruh tim.
   * `ST-002` → Model DB, API, & WS Co-op (`world_story_progress`, `npc_friendships`, `world_echoes`).
   * `ST-003` → Rutinitas harian, dialog dinamis, hadiah, & UI Kartu Persahabatan NPC.
   * `ST-004` → Integrasi Prologue, Arc 1, & Arc 2.
   * `ST-005` → Integrasi Arc 3 & 6 objek *World Echo* di 5 wilayah.
   * `ST-006` → Quest pribadi & rahasia 5 warga Greenvale.
   * `ST-007` → Arc 4–5, *Alaric* & *Lyra*, Pilihan Co-op, 3 Ending + Secret Ending, & integration tests.
