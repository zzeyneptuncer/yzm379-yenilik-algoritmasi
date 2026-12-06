# AGENTS.md — Yazılım Mühendisliği için TRIZ Yenilik Algoritması ve System 1 Harness Anayasası

Bu dosya ajan (model) ve geliştirici için bağlayıcı mühendislik kurallarını içerir. Varsayım yapma; aşağıdaki kurallara birebir uy.

## MADDE 1 — Çalışma Ortamı, Sürüm ve Harici Bağımlılık Sınırı
1. Ruby sürümü `3.4` (`.ruby-version`) olarak sabitlenmiştir.
2. Yalnızca Ruby standart kütüphanesi (`net/http`, `uri`, `json`, `minitest/autorun`, `stringio`, `optparse`, `rbconfig`) kullanılır. Harici `gem` kullanımı **YASAKTIR**.
3. Tüm Ruby kaynak ve test dosyaları `# frozen_string_literal: true` direktifi ile başlamalıdır.

## MADDE 2 — Güvenlik ve API Anahtarı Disiplini (Sıfır Puan Kuralı)
1. API anahtarları **KESİNLİKLE** kaynak koduna, test dosyalarına, yorum satırlarına veya Git geçmişine gömülemez.
2. Tüm API anahtarları çalışma zamanında yalnızca `ENV.fetch(...)` üzerinden okunur (`TYPESAFE_API_KEY`, `OPENROUTER_API_KEY` veya `GEMINI_API_KEY`).
3. Üretim akışında (`ruby yenilik.rb`) karar modeli yerine sabit `rand` veya serbest metin üreten düz sohbet botu (System 2 chat completion) kullanılması **KESİNLİKLE YASAKTIR**. Yalnızca kapalı seçenek kümesine kalibreli olasılık dağılımı döndüren System 1 Karar Modelleri (`TypeSafe Jev`, `OpenRouter Decisions API - Jev` veya `Google Gemini Decisions API - gemini-decision-1`) kullanılır.

## MADDE 3 — Ruby İdiyomları ve Metaprogramlama Sınırları
1. `method_missing` ve `respond_to_missing?` kullanımı **KESİNLİKLE YASAKTIR**.
2. Ruby çekirdek sınıflarına (`Object`, `String`, `Integer`, `Float`, `Symbol`, `Array`, `Hash`, `Kernel` vb.) açık sınıf (`monkey patch`) müdahalesi **KESİNLİKLE YASAKTIR**.
3. Sessiz `nil` tuzaklarına karşı JSON ve iç içe `Hash` erişimlerinde `.dig`, `.fetch` ve güvenli gezinme operatörü (`&.`) kullanılmalıdır.
4. `Symbol` ve `String` anahtar ayrımı açıkça korunmalıdır: dış API JSON yanıtlarındaki `String` anahtarlar ayrıştırma sınırında normalize edilmeli, iç veri yapılarında tutarlı `Symbol` / `String` sözleşmesi uygulanmalıdır.
5. Koleksiyon işlemlerinde `for` döngüleri yerine `Enumerable` blok metotları (`sort_by`, `max_by`, `select`, `reject`, `sum`, `to_h`, `all?`) tercih edilmelidir.

## MADDE 4 — Uygulama Mimarisi ve 4 Adımlı Akış (`ruby yenilik.rb`)
1. **Adım 1 (Niyet / Problem Girişi):** Kullanıcıdan serbest metin olarak yaşadığı yazılım mühendisliği problemi/niyeti alınır.
2. **Adım 2 (İyileştirilecek Problem — Paralel Karar):** 5 yazılım mühendisliği parametresi + `other` (`other/none` fail-closed seçeneği) sunulur. Kullanıcı seçim yaparken System 1 karar modeli arka planda (`Thread.new`) aynı seçenek kümesi üzerinden olasılık dağılımını hesaplar; modelin cevabı bu adımda kullanıcıya gösterilmez.
3. **Adım 3 (Bozulan Parametre / Çelişki ve TRIZ Çözüm Matrisi — Paralel Karar):**
   - Önce iyileştirme sırasında bozulan parametre (çelişki) 5 aday + `other` arasından seçilir (kullanıcı + paralel model).
   - Ardından seçilen `(iyileştirilen, bozulan)` çelişki çiftine özel TRIZ çözüm matrisinden 5 çözüm prensibi + `other` sunulur (kullanıcı + paralel model).
4. **Fail-Closed (`other/none`) Kapısı:** Seçeneklerde doğru karşılık olmadığında (kapsam dışı niyet veya modelin/kullanıcının `other` seçmesi) sistem uydurma analiz üretmez; fail-closed uyarısı vererek güvenli biçimde karne özetiyle turu sonlandırır.
5. **Adım 4 (Oyunlaştırılmış Karne ve Canlı Hız Kıyaslaması):**
   - Her adımda modelin 1. ve 2. güçlü olasılıkları, kullanıcının seçimi, olasılık farkına dayalı ceza puanı, XP, seviye/rozet ve modelin canlı yanıt süresi (`ms`) tablo ve özet satırlarıyla basılır.
   - Karne ekranında System 1 karar modelinin ölçülen milisaniye gecikmesi ile System 2 üretken LLM referans aralığı (`5.000–11.000 ms`) canlı olarak kıyaslanır.
   - Birden fazla tur/senaryo oynama desteği sunulur.

## MADDE 5 — Çalıştırma ve Doğrulama Komutları
```bash
# 1. Tüm Harness kapılarını (Sözdizimi + Gizli Anahtar Taraması + Anayasa + Minitest) çalıştır:
ruby bin/kontrol

# 2. Yalnızca ağsız (offline) Minitest birim testlerini çalıştır:
ruby -Ilib -Itest test/run_all.rb

# 3. CLI uygulamasını gerçek System 1 Karar API'si ile çalıştır (en az bir anahtar tanımlı olmalı):
#    PowerShell: $env:GEMINI_API_KEY="AIza..." ; ruby yenilik.rb
#    Bash/Zsh:   GEMINI_API_KEY="AIza..." ruby yenilik.rb
#    (Alternatifler: TYPESAFE_API_KEY veya OPENROUTER_API_KEY)
ruby yenilik.rb
```
