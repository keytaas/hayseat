# Añade la extensión HaySeatWidget al proyecto que genera `flutter create`.
require 'xcodeproj'

ios = File.expand_path('../ios', __dir__)
proj = Xcodeproj::Project.open(File.join(ios, 'Runner.xcodeproj'))
app = proj.targets.find { |t| t.name == 'Runner' }
abort 'ya existe HaySeatWidget' if proj.targets.any? { |t| t.name == 'HaySeatWidget' }

DEPLOY = '18.0'
shared = %w[S40Core.swift Intents.swift]
ext_only = %w[Widgets.swift Controls.swift HaySeatWidgetBundle.swift]

ext = proj.new_target(:app_extension, 'HaySeatWidget', :ios, DEPLOY, nil, :swift)

group = proj.main_group.new_group('HaySeatWidget', 'HaySeatWidget')
refs = {}
(shared + ext_only + %w[Info.plist HaySeatWidget.entitlements]).each do |f|
  refs[f] = group.new_reference(f)
end
ext.add_file_references((shared + ext_only).map { |f| refs[f] })
app.add_file_references(shared.map { |f| refs[f] })

runner_group = proj.main_group.children.find { |g| g.respond_to?(:path) && g.path == 'Runner' } || proj.main_group
shortcuts = runner_group.new_reference('HaySeatShortcuts.swift')
runner_group.new_reference('Runner.entitlements')
app.add_file_references([shortcuts])

%w[WidgetKit SwiftUI AppIntents CoreBluetooth].each { |fw| ext.add_system_framework(fw) }

ext.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.hayseat.hayseat.HaySeatWidget'
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['INFOPLIST_FILE'] = 'HaySeatWidget/Info.plist'
  s['CODE_SIGN_ENTITLEMENTS'] = 'HaySeatWidget/HaySeatWidget.entitlements'
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['SWIFT_VERSION'] = '5.0'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = DEPLOY
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['MARKETING_VERSION'] = '1.0'
  s['CURRENT_PROJECT_VERSION'] = '1'
  s['SKIP_INSTALL'] = 'YES'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  s['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
end

app.build_configurations.each do |c|
  c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = DEPLOY
  c.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements'
end
proj.build_configurations.each { |c| c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = DEPLOY }

# Incrustar la extensión en la app, antes de los scripts de Flutter
# (si va después, Xcode reporta un ciclo de dependencias).
embed = app.new_copy_files_build_phase('Embed Foundation Extensions')
embed.symbol_dst_subfolder_spec = :plug_ins
bf = embed.add_file_reference(ext.product_reference)
bf.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
app.build_phases.delete(embed)
app.build_phases.insert(app.build_phases.index(app.frameworks_build_phase) + 1, embed)
app.add_dependency(ext)

proj.save
puts 'HaySeatWidget añadido'
