Pod::Spec.new do |s|
  s.name             = 'OCPreview'
  s.version          = '0.1.0'
  s.summary          = 'Real-time Objective-C UI preview, powered by InjectionIII.'
  s.description      = <<-DESC
    OCPreview gives Objective-C projects live, hot-reload UI previews similar to
    Android Compose Preview. Annotate any ViewController with `// @Preview`, run
    in the Simulator, and see changes reflected instantly — no full rebuild needed.
    Powered by InjectionIII for incremental compilation and OC runtime injection.
  DESC

  s.homepage         = 'https://github.com/your-org/oc-preview'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'Your Name' => 'you@example.com' }
  s.source           = { :git => 'https://github.com/your-org/oc-preview.git', :tag => s.version.to_s }

  s.ios.deployment_target = '14.0'
  s.requires_arc = true

  s.source_files = 'OCPreview/**/*.{h,m}'
  s.public_header_files = 'OCPreview/**/*.h'

  s.frameworks = 'UIKit', 'Foundation'
  # FSEventStream is part of CoreServices (macOS/Catalyst) — on iOS use the
  # Darwin FSEvents SPI via CoreFoundation. The CoreServices link below is for
  # macOS/Catalyst builds; on pure iOS the FSEventStreamCreate symbols are
  # available without an explicit framework link.
  s.weak_frameworks = 'CoreServices'

  # OCPreview is debug-only — never ship in production
  s.pod_target_xcconfig = {
    'OTHER_CFLAGS' => '$(inherited) -DDEBUG=1',
    'ENABLE_BITCODE' => 'NO'
  }
end
