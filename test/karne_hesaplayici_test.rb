# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../lib/triz_matrisi'
require_relative '../lib/decision_client'
require_relative '../lib/karne_hesaplayici'

class KarneHesaplayiciTest < Minitest::Test
  Matris = YenilikAlgoritmasi::TrizMatrisi
  Karne = YenilikAlgoritmasi::KarneHesaplayici
  Yanit = YenilikAlgoritmasi::DecisionClient::KararYaniti

  def cozum_adaylari
    Matris.cozum_adaylari(iyilestirilen: 'performans_hiz', bozulan: 'bellek_ve_maliyet')
  end

  def yanit_uret(secim:, olasiliklar:, gecikme_ms: 145.4, guven: nil)
    Yanit.new(
      soru_id: 'triz_cozumu',
      secim: secim,
      guven: guven || olasiliklar.fetch(secim),
      olasiliklar: olasiliklar,
      gecikme_ms: gecikme_ms,
      model_adi: 'jev-1.14.0',
      saglayici: :typesafe,
      girdi_token: 120,
      cikti_token: 0
    )
  end

  def test_odev_ornegindeki_yuzde_80_onbellekleme_yuzde_15_paralellestirme_2_ceza_puani_verir
    model_yaniti = yanit_uret(
      secim: 'onbellekleme',
      olasiliklar: {
        'onbellekleme' => 0.80,
        'paralellestirme' => 0.15,
        'asenkron_kuyruk' => 0.03,
        'system1_karar_kapisi' => 0.01,
        'soyutlama' => 0.01,
        'other' => 0.00
      }
    )

    sonuc = Karne.adim_degerlendir(
      adim_etiketi: 'Adım 3 (Çözüm)',
      adaylar: cozum_adaylari,
      kullanici_id: 'paralellestirme',
      model_yaniti: model_yaniti
    )

    assert sonuc.makul_alternatif?
    assert_equal 2, sonuc.ceza_puani
    assert_equal(
      'Adım 3 (Çözüm): Model %80 Önbellekleme dedi (2. güçlü: %15 Paralelleştirme). ' \
      'Sen Paralelleştirme dedin → 2 ceza puanı.',
      sonuc.ozet_satiri
    )
  end

  def test_tam_isabet_yakin_zayif_ve_uzak_aday_ceza_basamaklari
    model_yaniti = yanit_uret(
      secim: 'onbellekleme',
      olasiliklar: {
        'onbellekleme' => 0.52,
        'asenkron_kuyruk' => 0.36,
        'paralellestirme' => 0.07,
        'soyutlama' => 0.04,
        'system1_karar_kapisi' => 0.01,
        'other' => 0.00
      }
    )

    tam = Karne.adim_degerlendir(
      adim_etiketi: 'Adım 3B',
      adaylar: cozum_adaylari,
      kullanici_id: 'onbellekleme',
      model_yaniti: model_yaniti
    )
    yakin = Karne.adim_degerlendir(
      adim_etiketi: 'Adım 3B',
      adaylar: cozum_adaylari,
      kullanici_id: 'asenkron_kuyruk',
      model_yaniti: model_yaniti
    )
    zayif = Karne.adim_degerlendir(
      adim_etiketi: 'Adım 3B',
      adaylar: cozum_adaylari,
      kullanici_id: 'paralellestirme',
      model_yaniti: model_yaniti
    )
    uzak = Karne.adim_degerlendir(
      adim_etiketi: 'Adım 3B',
      adaylar: cozum_adaylari,
      kullanici_id: 'system1_karar_kapisi',
      model_yaniti: model_yaniti
    )

    assert_equal 0, tam.ceza_puani
    assert tam.tam_isabet?

    assert_equal 1, yakin.ceza_puani
    assert yakin.yakin_aday?

    assert_equal 3, zayif.ceza_puani
    assert zayif.zayif_aday?

    assert_equal 4, uzak.ceza_puani
    assert uzak.uzak_aday?
  end

  def test_fail_closed_korundu_ve_ihlali_durumlari
    model_other = yanit_uret(
      secim: 'other',
      olasiliklar: {
        'onbellekleme' => 0.05,
        'paralellestirme' => 0.03,
        'asenkron_kuyruk' => 0.02,
        'soyutlama' => 0.01,
        'system1_karar_kapisi' => 0.01,
        'other' => 0.88
      }
    )

    korundu = Karne.adim_degerlendir(
      adim_etiketi: 'Adım 2',
      adaylar: cozum_adaylari,
      kullanici_id: 'other',
      model_yaniti: model_other
    )
    ihlal = Karne.adim_degerlendir(
      adim_etiketi: 'Adım 2',
      adaylar: cozum_adaylari,
      kullanici_id: 'onbellekleme',
      model_yaniti: model_other
    )

    assert_equal 0, korundu.ceza_puani
    assert korundu.fail_closed_korundu?

    assert_equal 5, ihlal.ceza_puani
    assert ihlal.fail_closed_ihlali?
  end

  def test_tur_karnesi_canli_ms_ve_system2_llm_hiz_kiyasini_hesaplar
    adim1 = Karne.adim_degerlendir(
      adim_etiketi: 'Adım 2 (Problem)',
      adaylar: Matris.problem_adaylari,
      kullanici_id: 'performans_hiz',
      model_yaniti: yanit_uret(
        secim: 'performans_hiz',
        olasiliklar: { 'performans_hiz' => 0.90, 'olceklenebilirlik' => 0.10 },
        gecikme_ms: 120.0
      )
    )
    adim2 = Karne.adim_degerlendir(
      adim_etiketi: 'Adım 3A (Çelişki)',
      adaylar: Matris.celiski_adaylari,
      kullanici_id: 'bellek_ve_maliyet',
      model_yaniti: yanit_uret(
        secim: 'bellek_ve_maliyet',
        olasiliklar: { 'bellek_ve_maliyet' => 0.85, 'disa_bagimlilik' => 0.15 },
        gecikme_ms: 180.0
      )
    )
    adim3 = Karne.adim_degerlendir(
      adim_etiketi: 'Adım 3B (Çözüm)',
      adaylar: cozum_adaylari,
      kullanici_id: 'onbellekleme',
      model_yaniti: yanit_uret(
        secim: 'onbellekleme',
        olasiliklar: { 'onbellekleme' => 0.80, 'paralellestirme' => 0.20 },
        gecikme_ms: 150.0
      )
    )

    karne = Karne.karne_olustur(
      niyet: 'Uygulamam çok yavaş',
      adimlar: [adim1, adim2, adim3],
      saglayici_etiketi: 'TypeSafe Jev [jev-1.14.0]',
      tur_no: 2
    )

    assert_equal 0, karne.toplam_ceza
    assert_equal 105, karne.toplam_xp
    assert_in_delta 450.0, karne.toplam_model_ms, 0.01
    assert_in_delta 150.0, karne.ortalama_model_ms, 0.01
    assert_operator karne.hiz_kiyasi.fetch(:hizlanma_katsayisi), :>, 50.0
    assert_includes karne.rozetler, 'Kusursuz System 1 Senkronu'
    assert_includes karne.rozetler, 'Işık Hızı Refleksi (<350 ms)'
    assert_includes karne.rozetler, 'Çoklu Senaryo Ustası (Tur 2)'
  end

  def test_method_missing_kesinlikle_tanimlanmamistir
    siniflar = [
      YenilikAlgoritmasi::TrizMatrisi,
      YenilikAlgoritmasi::DecisionClient,
      YenilikAlgoritmasi::DecisionClient::KararYaniti,
      YenilikAlgoritmasi::KarneHesaplayici,
      YenilikAlgoritmasi::KarneHesaplayici::AdimSonucu,
      YenilikAlgoritmasi::KarneHesaplayici::TurKarnesi
    ]

    siniflar.each do |sinif|
      metotlar = sinif.instance_methods(false) + sinif.private_instance_methods(false)
      refute_includes metotlar, :method_missing, "#{sinif} içinde method_missing yasaktır!"
      refute_includes metotlar, :respond_to_missing?, "#{sinif} içinde respond_to_missing? yasaktır!"
    end
  end
end
