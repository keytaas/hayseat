Pod::Spec.new do |s|
  s.name             = 'hayseat_shared'
  s.version          = '0.1.0'
  s.summary          = 'Puente entre HaySeat y su widget de iOS.'
  s.homepage         = 'https://github.com/keytaas/hayseat'
  s.license          = { :type => 'Private' }
  s.author           = { 'HaySeat' => 'noreply@example.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '13.0'
  s.swift_version    = '5.0'
end
