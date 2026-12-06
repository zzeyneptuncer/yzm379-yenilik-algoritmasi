# Yazılım Mühendisliği için TRIZ Yenilik Algoritması (`ruby yenilik.rb`)

> **Merkez Kavramlar:** *Hız (Düşünce Hızı vs. Işık Hızı)* · *System 1 Karar Modelleri (TypeSafe Jev / Gemini Decision 1)* · *Altshuller TRIZ Çelişki Matrisi*  
> **Teknoloji Yığını:** Ruby `3.4` (`.ruby-version`) · Standart Kütüphane (`net/http`, `uri`, `json`, `minitest`) · Sıfır Harici Gem

Bu proje, yazılım mühendisliğinde sık karşılaşılan mimari çelişkileri (**Altshuller TRIZ Yenilik Algoritması**) analiz ederken, kullanıcının mühendislik kararlarını arka planda paralel çalışan gerçek bir **System 1 Karar Modeli** (`TypeSafe Jev`, `OpenRouter Decisions Jev` veya ücretsiz `Google Gemini Decisions API`) ile milisaniyeler içinde kıyaslayan oyunlaştırılmış bir komut satırı (CLI) uygulamasıdır.

---

## İçindekiler

1. [Araştırma Görevi: Fortune 500 + TypeSafe Jev Kullanım Senaryosu (Kaynakçalı)](#1-araştırma-görevi-fortune-500--typesafe-jev-kullanım-senaryosu-kaynakçalı)
2. [Proje Mimarisi ve Dosya Yapısı](#2-proje-mimarisi-ve-dosya-yapısı)
3. [Kurulum ve Çalıştırma (`ruby yenilik.rb`)](#3-kurulum-ve-çalıştırma-ruby-yenilikrb)
4. [4 Adımlı Akış, Paralel Karar, Fail-Closed ve Oyunlaştırma Kuralları](#4-4-adımlı-akış-paralel-karar-fail-closed-ve-oyunlaştırma-kuralları)
5. [Örnek Terminal ve Karne Çıktısı](#5-örnek-terminal-ve-karne-çıktısı)
6. [Test ve Harness Doğrulaması (`ruby bin/kontrol`)](#6-test-ve-harness-doğrulaması-ruby-binkontrol)

---

## 1. Araştırma Görevi: Fortune 500 + TypeSafe Jev Kullanım Senaryosu (Kaynakçalı)

### 1.1. Metodolojik Şeffaflık Notu ("Tahmin Etme, Kaynağı Olmayanı Yazma")

TypeSafe AI, Eylül 2026'da yayımladığı **Jev** ("System One" karar modeli) sonrasında 9 Ekim 2026 tarihli resmi Series A duyurusunda ve *TechCrunch* haberinde **Fortune 500 şirketlerinin yaklaşık üçte birinin (~%25–%33) Jev'i aktif olarak kullandığını** (*"A third of the Fortune 500 are getting their Jev on"*) açıklamıştır [[1]](#kaynakça) [[2]](#kaynakça). Bununla birlikte kurumsal gizlilik sözleşmeleri (NDA) nedeniyle TypeSafe AI, resmi kurumsal sayfasında (`typesafe.ai/enterprise`) bireysel Fortune 500 şirketlerinin isimlerini doğrudan logo listesi olarak ifşa etmemiştir [[3]](#kaynakça).

Bu nedenle **varsayım veya uydurma şirket ismi yazmak yerine**, Fortune 500 şirketlerinin üretim ortamlarında TypeSafe Jev'in hangi somut problemleri çözdüğünü belgeleyen **iki doğrulanabilir birinci el mühendislik entegrasyonu ve saha raporu** aşağıda incelenmiştir:

---

### 1.2. Vaka 1 — Databricks (`ai_decide` & Unity Gateway ile Fortune 500 Yönetişimli Veri ve Triage Hatları)

- **Fortune 500 Bağlamı:** Fortune 500 şirketlerinin %60'ından fazlasına kurumsal veri gölü (Lakehouse) altyapısı sağlayan **Databricks**, regülasyona tabi büyük ölçekli kurumların verilerini şirket dışına çıkarmadan karar otomasyonu yapabilmesi için TypeSafe AI'ın **Jev (`jev-1.14.0`)** model mimarisini **Unity Gateway** ve yerleşik **`ai_decide()`** SQL/REST fonksiyonu olarak platformuna entegre etmiştir [[4]](#kaynakça).
- **Çözülen Mühendislik Problemi:**
  - Kurumsal veri boru hatlarında (Apache Spark / Lakeflow / SQL) milyonlarca yapılandırılmamış müşteri destek talebinin (support ticket triage) doğru departmana ve aciliyet sınıfına yönlendirilmesi,
  - Müşteri geri bildirimlerinin sabit hata/konu kategorilerine etiketlenmesi,
  - Kurumsal dokümanların hukuk veya uyumluluk (compliance) incelemesi gerektirip gerektirmediğinin otomatik kapılardan (gating) geçirilmesi [[4]](#kaynakça).
- **Neden Üretken LLM (System 2) Yerine Jev (System 1) Seçildi?**
  1. **Gereksiz Metin Üretimi ve Maliyet İsrafı:** Tek gereken bir kategori etiketi (`billing`, `technical`, `urgent`) veya `evet/hayır` olasılığı iken geleneksel sohbet LLM'leri ardışık token üretimi yapmakta ve kurumsal ölçekte (milyonlarca satır) yüksek maliyet oluşturmaktadır [[4]](#kaynakça) [[5]](#kaynakça).
  2. **Şema Kayması (Schema Drift) ve Ayrıştırma Hataları:** Üretken LLM'ler zaman zaman bozuk JSON, beklenmeyen markdown blokları veya önceden tanımlanmamış kategori isimleri uydurarak üretim boru hatlarını kırmaktadır. Jev / `ai_decide` ise metin üretemez; yalnızca kapalı aday kümesi (`Choice`), dereceli ölçek (`Score`) veya ikili olasılık (`Noul` / `Yes-No`) döndürerek tip hatalarını yapısal olarak sıfırlar [[3]](#kaynakça) [[4]](#kaynakça).
  3. **Hız ve Kurumsal Yönetişim:** Tek ileri geçişte (single forward pass) saniyenin kesrinde kalibreli olasılık üretir ve Unity Catalog erişim denetimleriyle doğrudan SQL içinden çağrılır [[4]](#kaynakça).

---

### 1.3. Vaka 2 — Sardine AI (`Sardine Flow` Üzerinden Fiserv [Fortune 500 #215] ve Kurumsal Ödeme/Fraud Ekosistemi)

- **Fortune 500 Bağlamı:** Müşteri ve iş ortağı ekosisteminde **Fiserv** (*2026 Fortune 500 listesi #215* [[6]](#kaynakça)) ve **GoDaddy** gibi kurumsal teknoloji/finans devlerinin yer aldığı gerçek zamanlı dolandırıcılık önleme ve uyumluluk (AML/KYB) platformu **Sardine**, Kasım 2026'da TypeSafe Jev'i canlı karar yığını **`Sardine Flow`** içinde üç gerçek dolandırıcılık problemi üzerinde test ettiği mühendislik raporunu yayımlamıştır [[7]](#kaynakça) [[3]](#kaynakça).
- **Çözülen Mühendislik Problemi:**
  1. Kartlı ödeme, oturum açma ve kurumsal hesap açılışı (KYB) anında müşteri beklerken saniyede yüzlerce kez koşturulan **gerçek zamanlı dolandırıcılık çetesi (fraud-ring) tespiti**,
  2. Klasik kural motorlarının ve regex ifadelerinin yıllardır yakalamakta zorlandığı karmaşık **ad–e-posta uyuşmazlığı** sinyallerinin canlı akışta değerlendirilmesi,
  3. Yapılandırılmamış KYB inceleme bulgularının dış yazılım ajanlarının doğrudan işleyebileceği tipli karar düğümlerine dönüştürülmesi [[7]](#kaynakça).
- **Neden Üretken LLM Yerine Jev Seçildi? (Ölçülmüş Saha Verileriyle):**
  1. **Gerçek Zamanlı Hız Kısıtı (~100 ms vs. Saniyeler):** Ödeme onayı sırasında yanıtın saniyenin kesrinde dönmesi zorunludur. Geleneksel üretken LLM'ler birkaç saniye gecikme yarattığı için canlı ödeme hattına sokulamazken, Jev çağrı başına **~100 ms** gecikmeyle gerçek zamanlı SLA sınırlarını karşılamıştır [[7]](#kaynakça).
  2. **Daha Yüksek Yakalama Başarısı (%93 vs. %62):** 29 sahte işlemden oluşan gerçek bir kart dolandırıcılığı çetesi (fraud ring) testinde **Anthropic Claude Sonnet 18/29 (%62)** ve klasik kural tabanlı motor **26/29 (%90)** yakalama sağlarken; **TypeSafe Jev 27/29 (%93)** yakalama oranına ulaşmıştır [[7]](#kaynakça).
  3. **25 Kat Daha Düşük Maliyet ve Kalibreli Güven:** 1.000'den az girdi tokenı ve **0 çıktı tokenı** ile çalışan Jev, LLM karşılaştırma koşularının **yaklaşık 1/25'i maliyetle** (`typesafe.ai/enterprise` verisine göre %90 daha ucuz) çalışmış; döndürdüğü kalibreli olasılıklar sayesinde yüksek güvenli işlemlerin otomatik onaylanıp sınır vakaların incelemeye aktarılmasına olanak tanımıştır [[3]](#kaynakça) [[7]](#kaynakça).

### Kaynakça

1. **TypeSafe AI (Resmi Duyuru, 9 Ekim 2026):** *TypeSafe AI raises Series AI* — https://typesafe.ai/blog/series-ai  
2. **TechCrunch (9 Ekim 2026):** *The maker of non-text AI model Jev valued at $7.5B just weeks after launch* — https://techcrunch.com/2026/10/09/the-maker-of-non-text-ai-model-jev-valued-at-7-5b-just-weeks-after-launch/  
3. **TypeSafe AI Enterprise Vaka Sayfası:** *Enterprise Machine-Native Intelligence & Customer Case Studies (Sardine, MotherDuck, Jack & Jill)* — https://typesafe.ai/enterprise  
4. **Databricks Mühendislik Blogu (2026):** *Introducing ai_decide: make fast decisions on your governed data* — https://www.databricks.com/blog/introducing-ai_decide-make-fast-decisions-your-governed-data  
5. **VentureBeat (2026):** *Companies are paying LLMs to generate text for decisions that only need a label. Jev offers a cheaper way* — https://venturebeat.com/ai/companies-are-paying-llms-to-generate-text-for-decisions-that-only-need-a-label-jev-offers-a-cheaper-way  
6. **Fortune 500 Resmi Şirket Profili (2026):** *Fiserv — Rank #215 on the Fortune 500* — https://fortune.com/company/fiserv/fortune500/  
7. **Sardine AI Mühendislik Blogu (Kasım 2026):** *We put TypeSafe AI's Jev to work on three fraud problems* — https://www.sardine.ai/blog/testing-typesafe-ais-jev-for-real-time-fraud-decisions  

---

## 2. Proje Mimarisi ve Dosya Yapısı

```text
.
├── .ruby-version                  # Ruby 3.4 sürüm kilidi
├── .gitignore                     # .env ve gizli anahtar sızıntısı koruması
├── AGENTS.md                      # Ajan ve proje mühendislik anayasası
├── CLAUDE.md -> AGENTS.md         # Sembolik bağ (Git mode 120000)
├── Rakefile                       # Standart `rake` / `rake test` görev tanımı
├── README.md                      # Fortune 500 + Jev araştırması, kurulum ve örnek çıktılar
├── yenilik.rb                     # Ana CLI giriş noktası (`ruby yenilik.rb`)
├── bin/
│   └── kontrol                    # Sözdizimi + Secret taraması + Anayasa + Minitest kancası
├── lib/
│   ├── triz_matrisi.rb            # 5x5 Yazılım Mühendisliği TRIZ Çelişki ve Çözüm Matrisi
│   ├── decision_client.rb         # Net::HTTP + JSON System 1 Karar API istemcisi (ENV.fetch)
│   ├── karne_hesaplayici.rb       # Olasılık tabanlı ceza puanı, XP, rozet ve hız kıyas motoru
│   ├── terminal_ui.rb             # Renkli ANSI tablo ve terminal sunum katmanı
│   └── yenilik_oyunu.rb           # Paralel Thread.new yürütmeli 4 adımlı interaktif akış
├── test/
│   ├── run_all.rb                 # Tüm Minitest birim testlerini tek seferde koşan yükleyici
│   ├── triz_matrisi_test.rb       # 5x5 çelişki matrisi ve Symbol/String güvenlik testleri
│   ├── decision_client_test.rb    # Sahte HTTP taşıyıcıyla ağsız API ve ENV.fetch testleri
│   ├── karne_hesaplayici_test.rb  # Ceza puanı basamakları, fail-closed ve ms kıyas testleri
│   └── yenilik_oyunu_test.rb      # Uçtan uca 4 adımlı CLI, fail-closed ve çoklu tur testi
└── logs/
    ├── ornek_terminal_karnesi.txt     # 3 turluk tam uygulama ve karne çıktısı kaydı
    └── kontrol_ve_minitest_ciktisi.txt # bin/kontrol ve Minitest yeşil doğrulama çıktısı
```

---

## 3. Kurulum ve Çalıştırma (`ruby yenilik.rb`)

### Ön Koşullar
- **Ruby 3.4+** (`ruby -v` ile doğrulayın; harici `gem install` gerekmez).
- Aşağıdaki **System 1 Decision API** sağlayıcılarından herhangi birine ait ortam değişkeni (API anahtarı kesinlikle koda gömülmez, `ENV.fetch(...)` ile okunur):
  1. **Google Gemini Decisions API (`gemini-decision-1` — Ücretsiz Katman):** [Google AI Studio](https://aistudio.google.com/apikey) üzerinden ücretsiz anahtar alabilirsiniz (200 istek/dk, 0 çıktı token ücreti).
  2. **OpenRouter Decisions API (`typesafe/jev-1.14`):** `OPENROUTER_API_KEY` ile OpenRouter `/api/alpha/decisions` uç noktasını kullanır.
  3. **TypeSafe Jev System One API (`jev-latest`):** `TYPESAFE_API_KEY` ile doğrudan `api.typesafe.ai/v1/systemone` uç noktasını kullanır.

### Çalıştırma Komutları

**Windows PowerShell:**
```powershell
# Seçenek A — Ücretsiz Google Gemini Decisions API (gemini-decision-1)
$env:GEMINI_API_KEY="AIza..."
ruby yenilik.rb

# Seçenek B — OpenRouter Jev Decisions API (typesafe/jev-1.14)
$env:OPENROUTER_API_KEY="sk-or-..."
ruby yenilik.rb --provider openrouter

# Seçenek C — TypeSafe Jev Native API (jev-latest)
$env:TYPESAFE_API_KEY="ts_..."
ruby yenilik.rb --provider typesafe
```

**macOS / Linux (Bash / Zsh):**
```bash
GEMINI_API_KEY="AIza..." ruby yenilik.rb
```

**Yardımcı Bayraklar:**
```bash
ruby yenilik.rb --help          # Komut satırı seçeneklerini listeler
ruby yenilik.rb --no-color      # ANSI renk kodlarını kapatır
ruby yenilik.rb --single-round  # Tek tur sonunda oturumu kapatır
```

---

## 4. 4 Adımlı Akış, Paralel Karar, Fail-Closed ve Oyunlaştırma Kuralları

1. **Adım 1 — Niyet / Problem Girişi:** Kullanıcı yaşadığı yazılım mühendisliği darboğazını serbest metin olarak yazar (veya hızlı deneme için `H1..H5` hazır senaryolarından birini seçebilir).
2. **Adım 2 — İyileştirilecek Problemi Seçme:** 5 mühendislik parametresi + `other` (`other/none — Fail-Closed`) listelenir. Ekran basıldığı anda arka planda `Thread.new` ile System 1 karar modeli paralel olarak çağrılır; modelin yanıtı kullanıcıya **gösterilmez**.
3. **Adım 3A & 3B — Bozulan Parametre (Çelişki) ve TRIZ Çözüm Matrisi:**
   - Önce iyileştirme yapılırken neyin bozulduğu (çelişki) 5 aday + `other` içinden seçilir (kullanıcı + paralel model).
   - Ardından `TrizMatrisi.cozum_adaylari(iyilestirilen:, bozulan:)` kesişiminden gelen **5 TRIZ çözüm prensibi + `other`** sunulur (kullanıcı + paralel model).
4. **Fail-Closed (`other/none`) Güvenlik Kapısı:** Girilen niyet yazılım mühendisliği kapsamı dışındaysa (örn. *"Akşam ne yemek pişirsem?"*) veya aday kümesinde doğru karşılık yoksa model yüksek olasılıkla `other` seçer (veya güven skoru `< %40` kalır). Sistem uydurma TRIZ tavsiyesi üretmek yerine **Fail-Closed Uyarısı** basarak akışı güvenli biçimde keser ve karneyi gösterir.
5. **Adım 4 — Olasılık Kalibrasyonlu Ceza Puanı ve Hız Kıyaslaması:**

| Karşılaştırma Durumu | Koşul (`p_max` vs. `p_user`) | Ceza Puanı | Kazanılan XP |
| :--- | :--- | :---: | :---: |
| **Tam İsabet** | Kullanıcının seçimi modelin 1. adayı ile aynı | **0 puan** | `+35 XP` |
| **Fail-Closed Korundu** | Kapsam dışı senaryoda hem model hem kullanıcı `other` dedi | **0 puan** | `+35 XP` |
| **Yakın Aday** | Olasılık farkı `<= %25` veya `>= %28` olasılıklı 2. güçlü aday | **1 puan** | `+24 XP` |
| **Makul Alternatif** | Modelin 2. güçlü adayı veya `p_user >= %10` *(örn. %80 vs %15)* | **2 puan** | `+15 XP` |
| **Zayıf Aday** | `%3 <= p_user < %10` aralığındaki düşük olasılıklı tercih | **3 puan** | `+5 XP` |
| **Uzak Aday** | `p_user < %3` (matrisle uyumsuz tercih) | **4 puan** | `0 XP` |
| **Fail-Closed İhlali** | Model `other` derken zorlama seçim yapılması (veya tersi) | **5 puan** | `0 XP` |

---

## 5. Örnek Terminal ve Karne Çıktıları

3 turluk kesintisiz tam terminal kaydının tamamı depo içindeki [`logs/ornek_terminal_karnesi.txt`](logs/ornek_terminal_karnesi.txt) dosyasında yer almaktadır.

### 5.1. Tur #1 — 4 Adımlı Akış, Ceza Puanı ve System 1 vs. System 2 Hız Karnesi

```text
╔════════════════════════════════════════════════════════════════════════════════════════════╗
║            YAZILIM MÜHENDİSLİĞİ İÇİN TRIZ YENİLİK ALGORİTMASI (System 1 + TRIZ)            ║
║  Aktif Karar Motoru: Google Gemini Decisions API (gemini-decision-1) [gemini-decision-1]   ║
╚════════════════════════════════════════════════════════════════════════════════════════════╝

┌─ [ADIM 1] Niyet / Yazılım Mühendisliği Problemi Girişi (Tur #1) ─────────────────────────
│ Yaşadığınız yazılım/sistem mühendisliği darboğazını kendi cümlelerinizle yazın (Çıkış: q).
└─▸ Probleminiz / Niyetiniz: AI ile günde 10.000 satır kod üretiyoruz, code review darboğaz oldu.

┌─ [ADIM 2] İyileştirilecek Yazılım Mühendisliği Problemini Seçin ─────────────────────────
│   1) Performans ve Yanıt Hızı [TRIZ #9 (Hız)]
│   2) Üretim Hızı ve Kod Teslim Akışı [TRIZ #39 (Üretkenlik)]
│   3) Kod Tekrarını Azaltma ve Modülerlik [TRIZ #33 (Kullanım Kolaylığı / DRY)]
│   4) Ölçeklenebilirlik ve Eşzamanlı Kapasite [TRIZ #26 (Kapasite / Miktar)]
│   5) Güvenilirlik ve Tip/Şema Doğruluğu [TRIZ #27 (Güvenilirlik)]
│   6) Diğer / Kapsam Dışı (other/none — Fail-Closed) [Fail-Closed Sınır Kapısı]
│ (Arka planda System 1 karar modeli paralel olarak olasılık dağılımını hesaplıyor...)
└─▸ Seçiminiz (1-6): 2

┌─ [ADIM 3A] Bozulan Parametreyi (Mühendislik Çelişkisini) Seçin ───────────────────────────
│ 'Üretim Hızı ve Kod Teslim Akışı' parametresini iyileştirirken ne bozulur / negatif etkilenir?
│   1) Bellek (RAM) ve Altyapı Maliyeti Artışı [TRIZ #2 / #19 (Ağırlık ve Enerji Harcaması)]
│   2) Code Review Darboğazı ve Teknik Hakimiyet Kaybı [TRIZ #37 (Kontrol ve Ölçüm Zorluğu)]
│   3) Dışa Bağımlılık ve Mimari Karmaşıklık [TRIZ #36 (Aygıt Karmaşıklığı)]
│   4) Veri Tutarlılığı (Consistency) veya Ek Gecikme [TRIZ #28 (Ölçüm Doğruluğu / Gecikme)]
│   5) Bakım, Hata Ayıklama ve Test Zorluğu [TRIZ #38 (Otomasyon Karmaşıklığı)]
│   6) Diğer / Uygun Çelişki Yok (other/none — Fail-Closed) [Fail-Closed Sınır Kapısı]
└─▸ Seçiminiz (1-6): 2

┌─ [ADIM 3B] TRIZ Yazılım Mühendisliği Çözüm Prensibini Seçin ──────────────────────────────
│ 'Üretim Hızı ve Kod Teslim Akışı' vs. 'Code Review Darboğazı ve Teknik Hakimiyet Kaybı' çelişkisini hangi TRIZ prensibi aşar?
│   1) Kademeli Doğrulama (Otomatik Harness + Risk Tabanlı İnceleme) [TRIZ #15 & #23]
│   2) Soyutlama (Port & Adapter / İnce İç Çekirdek) [TRIZ #1 & #24]
│   3) System 1 Karar Kapısı (Kalibreli Olasılık ve Fail-Closed Yönlendirme) [TRIZ #2]
│   4) Değişmez Veri Yapıları (Immutability & Saf Fonksiyonlar) [TRIZ #35]
│   5) Paralelleştirme (Eşzamanlı İş Parçacığı / Dağıtık Koşum) [TRIZ #5]
│   6) Diğer / Uygun TRIZ Çözümü Yok (other/none — Fail-Closed) [Fail-Closed Sınır Kapısı]
└─▸ Seçiminiz (1-6): 5

╔════════════════════════════════════════════════════════════════════════════════════════════╗
║                 ADIM 4 — OYUNLAŞTIRILMIŞ TRIZ & SYSTEM 1 KARNESİ (TUR #1)                  ║
╚════════════════════════════════════════════════════════════════════════════════════════════╝
  Niyet / Problem: AI ile günde 10.000 satır kod üretiyoruz, code review darboğaz oldu.
  Karar Modeli   : Google Gemini Decisions API (gemini-decision-1) [gemini-decision-1]

  Adım                │ Model #1 (%Güven)        │ Senin Seçimin (%Model) │ Ceza   │ Yanıt(ms)
  ───────────────────┼──────────────────────────┼────────────────────────┼────────┼──────────
  Adım 2 (Problem)    │ %88 Üretim Hızı ve Kod … │ Üretim Hızı ve Kod Te… │ 0 puan │   142.3 ms
  Adım 3A (Çelişki)   │ %86 Code Review Darboğa… │ Code Review Darboğazı… │ 0 puan │   156.7 ms
  Adım 3B (Çözüm)     │ %80 Kademeli Doğrulama   │ Paralelleştirme (%15)  │ 2 puan │   131.0 ms

  ── Adım Adım Olasılık Karşılaştırması ──
  • Adım 2 (Problem): Model %88 Üretim Hızı ve Kod Teslim Akışı dedi (2. güçlü: %6 Güvenilirlik ve Tip/Şema Doğruluğu). Sen Üretim Hızı ve Kod Teslim Akışı dedin → 0 ceza puanı (Tam Uyum!).
  • Adım 3A (Çelişki): Model %86 Code Review Darboğazı ve Teknik Hakimiyet Kaybı dedi (2. güçlü: %9 Bakım, Hata Ayıklama ve Test Zorluğu). Sen Code Review Darboğazı ve Teknik Hakimiyet Kaybı dedin → 0 ceza puanı (Tam Uyum!).
  • Adım 3B (Çözüm): Model %80 Kademeli Doğrulama dedi (2. güçlü: %15 Paralelleştirme). Sen Paralelleştirme dedin → 2 ceza puanı.

  ── ⚡ Hız Ölçümü: System 1 (Karar Modeli) vs. System 2 (Generative LLM) ──
  • System 1 Canlı Toplam Süre   : 430.0 ms (Ortalama: 143.33 ms/adım | Çıktı Tokenı: 0)
  • System 2 LLM Referans Süresi : 15.000 - 33.000 ms (Adım başı 5.000 - 11.000 ms, serbest metin üretimi)
  • Canlı Hızlanma Katsayısı     : ~55.8x DAHA HIZLI
    ↳ Ölçüm Notu: System 1 karar modeli 3 kararı toplam 430.0 ms'de (ort. 143.33 ms/karar, 0 çıktı tokenı) üretti; serbest metin üreten System 2 LLM'e (~8.000 ms/karar) kıyasla ~55.8x daha hızlı!

  ── 🏆 Oyunlaştırma Skoru ve Rozetler ──
  • Toplam Ceza Puanı : 2 ceza puanı
  • Toplam Deneyim    : 85 XP (Model Uyum Oranı: %81.0)
  • Mühendislik Ünvanı: Kıdemli TRIZ Mühendisi (Seviye 4)
  • Rozetler          : [Işık Hızı Refleksi (<350 ms)]
```

### 5.2. Fail-Closed (`other/none`) Kapısı ve Çoklu Tur Oturum Özeti Çıktısı

```text
└─▸ Probleminiz / Niyetiniz: Bugün akşam yemeğinde ne pişirsem?
└─▸ Seçiminiz (1-6): 6

╔════════════════════════════════════════════════════════════════════════════════════════════╗
║                  ⚠ FAIL-CLOSED GÜVENLİK KAPISI DEVREYE GİRDİ (other/none)                  ║
╚════════════════════════════════════════════════════════════════════════════════════════════╝
  System 1 karar modeli 'Adım 2 (Problem)' aşamasında seçenek kümesinde güvenli bir karşılık bulamadı (other/none olasılığı: %94.0, en yüksek güven: %94.0). Uydurma TRIZ önerisi üretmemek için akış fail-closed ilkesiyle güvenli biçimde sonlandırıldı.

╔════════════════════════════════════════════════════════════════════════════════════════════╗
║                 ADIM 4 — OYUNLAŞTIRILMIŞ TRIZ & SYSTEM 1 KARNESİ (TUR #3)                  ║
╚════════════════════════════════════════════════════════════════════════════════════════════╝
  Niyet / Problem: Bugün akşam yemeğinde ne pişirsem?
  Karar Modeli   : Google Gemini Decisions API (gemini-decision-1) [gemini-decision-1]

  Adım                │ Model #1 (%Güven)        │ Senin Seçimin (%Model) │ Ceza   │ Yanıt(ms)
  ───────────────────┼──────────────────────────┼────────────────────────┼────────┼──────────
  Adım 2 (Problem)    │ %94 Diğer / Kapsam Dışı  │ Diğer / Kapsam Dışı (… │ 0 puan │   108.5 ms

  ── 🏆 Oyunlaştırma Skoru ve Rozetler ──
  • Toplam Ceza Puanı : 0 ceza puanı
  • Toplam Deneyim    : 35 XP (Model Uyum Oranı: %100.0)
  • Mühendislik Ünvanı: Fail-Closed Sınır Muhafızı (S-Seviye)
  • Rozetler          : [Kusursuz System 1 Senkronu] [Fail-Closed Muhafızı] [Işık Hızı Refleksi (<350 ms)] [Çoklu Senaryo Ustası (Tur 3)]

┌─ ÇOKLU TUR OTURUM ÖZETİ ──────────────────────────────────────────────────────────────────
│ Tamamlanan Tur Sayısı : 3 tur (7 paralel karar)
│ Toplam Ceza Puanı     : 2 ceza puanı
│ Toplam Kazanılan XP   : 225 XP (Ortalama Uyum: %93.7)
│ Ortalama System 1 Hızı: 130.19 ms / karar
│ Kazanılan Rozetler    : Işık Hızı Refleksi (<350 ms) | Kusursuz System 1 Senkronu | TRIZ Çelişki Avcısı | Çoklu Senaryo Ustası (Tur 2) | Fail-Closed Muhafızı | Çoklu Senaryo Ustası (Tur 3)
└───────────────────────────────────────────────────────────────────────────────────────────
```

---

## 6. Test ve Harness Doğrulaması (`ruby bin/kontrol`)

Tüm birim testleri (`test/`) sahte HTTP taşıyıcılar ve sahte karar istemcileriyle **ağ bağlantısına ihtiyaç duymadan (%100 offline)** çalışır (tam çıktı: [`logs/kontrol_ve_minitest_ciktisi.txt`](logs/kontrol_ve_minitest_ciktisi.txt)):

```bash
# Tam doğrulama kapısı (.ruby-version + ruby -c + Secret Taraması + Anayasa + Minitest):
ruby bin/kontrol

# Alternatif test komutları:
rake test
ruby -Ilib -Itest test/run_all.rb
```

```text
Run options: --seed 65360

# Running:

..................

Finished in 0.004590s, 3921.6540 runs/s, 238349.4181 assertions/s.

18 runs, 1094 assertions, 0 failures, 0 errors, 0 skips

------------------------------------------------------------
[BAŞARILI] Tüm Harness kontrolleri ve Minitest birim testleri YEŞİL!
------------------------------------------------------------
```
