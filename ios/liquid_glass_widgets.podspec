#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint liquid_glass_widgets.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'liquid_glass_widgets'
  s.version          = '1.37.0'
  s.summary          = 'Bridges iOS UIKit system geometry and Reduce Transparency state.'
  s.description      = <<-DESC
Reads UIKit reserved regions (such as iPhone Duo's status cluster) and native
Reduce Transparency state for the liquid_glass_widgets package.
                       DESC
  s.homepage         = 'https://github.com/sdegenaar/liquid_glass_widgets'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Sebastian Degenaar' => 'https://github.com/sdegenaar' }
  s.source           = { :path => '.' }
  s.source_files = 'liquid_glass_widgets/Sources/liquid_glass_widgets/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
