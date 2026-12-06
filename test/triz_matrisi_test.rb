# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../lib/triz_matrisi'

class TrizMatrisiTest < Minitest::Test
  Matris = YenilikAlgoritmasi::TrizMatrisi

  def test_problem_ve_celiski_kumeleri_5_aday_arti_other_icerir
    problemler = Matris.problem_adaylari
    celiskiler = Matris.celiski_adaylari

    assert_equal 6, problemler.size
    assert_equal 6, celiskiler.size
    assert_equal 'other', problemler.last.fetch(:id)
    assert_equal 'other', celiskiler.last.fetch(:id)
  end

  def test_tum_5x5_celiski_matrisi_hucresi_gecerli_5_cozum_arti_other_doner
    Matris::PROBLEMLER.each do |problem|
      Matris::CELISKILER.each do |celiski|
        adaylar = Matris.cozum_adaylari(
          iyilestirilen: problem.fetch(:id),
          bozulan: celiski.fetch(:id)
        )

        assert_equal 6, adaylar.size, "#{problem[:id]} x #{celiski[:id]} hücresi 6 seçenek döndürmeli"
        id_listesi = adaylar.map { |a| a.fetch(:id) }
        assert_equal id_listesi.uniq, id_listesi, 'Çözüm adayları tekrarsız olmalı'
        assert_equal 'other', id_listesi.last

        adaylar.each do |aday|
          refute_empty aday.fetch(:baslik)
          refute_empty aday.fetch(:triz_kodu)
          refute_empty aday.fetch(:aciklama)
        end
      end
    end
  end

  def test_symbol_ve_string_anahtarlarla_guvenli_erisim
    adaylar = Matris.cozum_adaylari(iyilestirilen: :performans_hiz, bozulan: :bellek_ve_maliyet)
    assert_equal 'onbellekleme', adaylar.first.fetch(:id)

    bulunan_sym = Matris.aday_bul(adaylar, :onbellekleme)
    bulunan_str = Matris.aday_bul(adaylar, 'onbellekleme')
    assert_equal bulunan_str, bulunan_sym
    assert_nil Matris.aday_bul(adaylar, :olmayan_prensip)
  end

  def test_tanimsiz_problem_veya_celiski_argument_error_firlatir
    assert_raises(ArgumentError) do
      Matris.cozum_adaylari(iyilestirilen: 'bilinmeyen', bozulan: 'bellek_ve_maliyet')
    end

    assert_raises(ArgumentError) do
      Matris.cozum_adaylari(iyilestirilen: 'performans_hiz', bozulan: 'bilinmeyen')
    end
  end

  def test_criteria_sozlugu_string_anahtarli_hash_uretir
    sozluk = Matris.criteria_sozlugu(Matris.problem_adaylari)

    assert_kind_of Hash, sozluk
    assert_equal 6, sozluk.size
    assert(sozluk.keys.all? { |k| k.is_a?(String) })
    assert_includes sozluk.fetch('performans_hiz'), 'TRIZ #9'
    assert_includes sozluk.fetch('other'), 'Fail-Closed'
  end
end
