#!/usr/bin/env ruby
# frozen_string_literal: true

require 'optparse'
require_relative 'lib/triz_matrisi'
require_relative 'lib/decision_client'
require_relative 'lib/karne_hesaplayici'
require_relative 'lib/terminal_ui'
require_relative 'lib/yenilik_oyunu'

[$stdout, $stderr].each do |akis|
  akis.sync = true if akis.respond_to?(:sync=)
  akis.set_encoding(Encoding::UTF_8) if akis.respond_to?(:set_encoding)
end
$stdin.set_encoding(Encoding::UTF_8) if $stdin.respond_to?(:set_encoding)

secenekler = {
  saglayici: nil,
  model: nil,
  renkli: !ENV.key?('NO_COLOR'),
  tek_tur: false
}

ayristirici = OptionParser.new do |opts|
  opts.banner = 'Kullanım: ruby yenilik.rb [seçenekler]'

  opts.on('-p', '--provider SAGLAYICI', 'Karar API sağlayıcısı: typesafe, openrouter veya gemini') do |deger|
    secenekler[:saglayici] = deger.to_sym
  end

  opts.on('-m', '--model MODEL', 'Kullanılacak System 1 karar modeli adı') do |deger|
    secenekler[:model] = deger
  end

  opts.on('--no-color', 'ANSI terminal renklerini devre dışı bırakır') do
    secenekler[:renkli] = false
  end

  opts.on('--single-round', 'Yalnızca tek tur çalıştırıp çıkar') do
    secenekler[:tek_tur] = true
  end

  opts.on('-h', '--help', 'Bu yardım mesajını gösterir') do
    puts opts
    exit 0
  end
end

begin
  ayristirici.parse!(ARGV)

  istemci = YenilikAlgoritmasi::DecisionClient.new(
    saglayici: secenekler[:saglayici],
    model: secenekler[:model]
  )

  oyun = YenilikAlgoritmasi::YenilikOyunu.new(
    decision_client: istemci,
    renkli: secenekler[:renkli],
    coklu_tur: !secenekler[:tek_tur]
  )
  oyun.baslat
rescue YenilikAlgoritmasi::DecisionClient::AnahtarEksikHatasi => e
  warn "\n[YAPILANDIRMA HATASI] #{e.message}"
  warn "\nÖrnek çalıştırma komutları (API anahtarı koda gömülmez, ortam değişkeninden okunur):"
  warn '  • Google Gemini Decisions API (Ücretsiz):'
  warn '      PowerShell : $env:GEMINI_API_KEY="ANAHTARINIZ" ; ruby yenilik.rb'
  warn '      Bash / Zsh : GEMINI_API_KEY="ANAHTARINIZ" ruby yenilik.rb'
  warn '  • OpenRouter Jev Decisions API:'
  warn '      PowerShell : $env:OPENROUTER_API_KEY="ANAHTARINIZ" ; ruby yenilik.rb'
  warn '  • TypeSafe Jev System One API:'
  warn '      PowerShell : $env:TYPESAFE_API_KEY="ANAHTARINIZ" ; ruby yenilik.rb'
  exit 1
rescue YenilikAlgoritmasi::DecisionClient::KararHatasi, ArgumentError, OptionParser::InvalidOption => e
  warn "\n[ÇALIŞMA ZAMANI HATASI] #{e.message}"
  exit 1
rescue Interrupt
  puts "\nOturum kullanıcı tarafından sonlandırıldı."
  exit 0
end
