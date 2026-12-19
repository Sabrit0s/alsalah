# بيضيف target ويدجت iOS (PrayerWidget) لمشروع Xcode، وبيضيف App Group للتطبيق.
# الويدجت محتاج iOS 16 (التطبيق نفسه شغال من iOS 15).
# اتشغل مرة واحدة والنتيجة متسجلة في Git؛ تشغيله تاني مش بيعمل حاجة.
#   gem install xcodeproj && ruby tools/add_ios_widget.rb
require 'xcodeproj'

project_path = File.expand_path('../ios/Runner.xcodeproj', __dir__)
project = Xcodeproj::Project.open(project_path)
runner = project.targets.find { |t| t.name == 'Runner' }
abort 'Runner target not found' unless runner
if project.targets.any? { |t| t.name == 'PrayerWidget' }
  puts 'PrayerWidget already exists'
  exit 0
end

group = project.main_group.new_group('PrayerWidget', 'PrayerWidget')
swift = group.new_file('PrayerWidget.swift')
group.new_file('Info.plist')
group.new_file('PrayerWidget.entitlements')
runner_group = project.main_group.children.find { |g| g.display_name == 'Runner' }
runner_group.new_file('Runner.entitlements')

widget = project.new_target(:app_extension, 'PrayerWidget', :ios, '16.0', nil, :swift)
widget.add_file_references([swift])
# xcodeproj بيضيف Foundation بمسار SDK ثابت؛ مش محتاجينه (Swift بيربطه لوحده).
widget.frameworks_build_phase.files.dup.each do |bf|
  next unless bf.display_name == 'Foundation.framework'
  ref = bf.file_ref
  widget.frameworks_build_phase.remove_build_file(bf)
  ref.remove_from_project
end
%w[WidgetKit SwiftUI].each do |fw|
  ref = project.frameworks_group.new_file("System/Library/Frameworks/#{fw}.framework", :sdk_root)
  widget.frameworks_build_phase.add_file_reference(ref, true)
end

flutter = project.main_group.children.find { |g| g.display_name == 'Flutter' }
xcconfig = lambda do |name|
  flutter.files.find { |f| File.basename(f.path) == "#{name}.xcconfig" } or abort("#{name}.xcconfig not found")
end

widget.build_configurations.each do |config|
  base = config.name == 'Debug' ? 'Debug' : 'Release'
  config.base_configuration_reference = xcconfig.call(base)
  s = config.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.ahmedsabry.alsalah.PrayerWidget'
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['INFOPLIST_FILE'] = 'PrayerWidget/Info.plist'
  s['CODE_SIGN_ENTITLEMENTS'] = 'PrayerWidget/PrayerWidget.entitlements'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0'
  s['SWIFT_VERSION'] = '5.0'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['SKIP_INSTALL'] = 'YES'
  s['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['CURRENT_PROJECT_VERSION'] = '$(FLUTTER_BUILD_NUMBER)'
  s['MARKETING_VERSION'] = '$(FLUTTER_BUILD_NAME)'
end

runner.build_configurations.each do |config|
  config.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements'
end

# التطبيق بيستنى الويدجت يتبني، وبعدين بيحطه جوه.
runner.add_dependency(widget)
embed = runner.new_copy_files_build_phase('Embed Foundation Extensions')
embed.symbol_dst_subfolder_spec = :plug_ins
embed.add_file_reference(widget.product_reference, true).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }

# لازم يتحط قبل "Thin Binary" وإلا Xcode بيطلع خطأ "Cycle inside Runner".
phases = runner.build_phases
phases.delete(embed)
thin = phases.index { |p| p.respond_to?(:name) && p.name == 'Thin Binary' }
phases.insert(thin || phases.length, embed)

project.save
puts 'Added PrayerWidget'
