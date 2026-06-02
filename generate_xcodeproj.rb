#!/usr/bin/env ruby
# frozen_string_literal: true

# generate_xcodeproj.rb
# 用 Ruby + xcodeproj 生成标准 Xcode 工程（无需 XcodeGen）。
# 生成：decorateHelper.xcodeproj
#   - decorateHelper (iOS Application, 主 App target，含 Siri 意图处理)
#   - decorateHelperTests (iOS Unit Test)
#
# 说明：原 decorateHelperIntents（Siri 意图扩展）已并入主 App：
#   - 意图定义（Sources/Shared）仅编入主 App；
#   - 意图处理由 Sources/App/IntentsApp/IntentHandling.swift 在 App 内完成
#     （donate + .onContinueUserActivity 分发到真实业务闭包）。
#
# 用法：ruby generate_xcodeproj.rb
# 之后：xcodebuild -project decorateHelper.xcodeproj -scheme decorateHelper \
#        -configuration Debug -sdk iphonesimulator \
#        -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build

require 'xcodeproj'
require 'find'
require 'fileutils'

ROOT = File.expand_path(File.dirname(__FILE__))
PROJECT_NAME = 'decorateHelper'
PROJECT_PATH = File.join(ROOT, "#{PROJECT_NAME}.xcodeproj")

APP_SOURCES   = File.join(ROOT, 'Sources/App')
SHARED_SOURCES  = File.join(ROOT, 'Sources/Shared')
TESTS_SOURCES   = File.join(ROOT, 'Tests')
UI_TESTS_SOURCES = File.join(ROOT, 'UITests')
RESOURCES_DIR = File.join(ROOT, 'Sources/App/Resources')
CONFIG_DIR    = File.join(ROOT, 'Config')

APP_PLIST     = 'Config/App-Info.plist'

APP_BUNDLE_ID     = 'com.nevermoos.decoratehelper'

# ---------------------------------------------------------------------------
# 防御性检查：关键目录/文件存在
# ---------------------------------------------------------------------------
missing = []
missing << APP_SOURCES   unless Dir.exist?(APP_SOURCES)
missing << SHARED_SOURCES  unless Dir.exist?(SHARED_SOURCES)
missing << TESTS_SOURCES   unless Dir.exist?(TESTS_SOURCES)
missing << RESOURCES_DIR unless Dir.exist?(RESOURCES_DIR)
missing << CONFIG_DIR    unless Dir.exist?(CONFIG_DIR)
missing << File.join(ROOT, APP_PLIST)     unless File.exist?(File.join(ROOT, APP_PLIST))
unless missing.empty?
  warn "[generate_xcodeproj] 缺少必要路径，无法生成工程：\n  - #{missing.join("\n  - ")}"
  warn '[generate_xcodeproj] 请先由工程师创建源码与配置文件。'
  exit 1
end

# ---------------------------------------------------------------------------
# 创建工程
# ---------------------------------------------------------------------------
FileUtils.rm_rf(PROJECT_PATH) if Dir.exist?(PROJECT_PATH)
project = Xcodeproj::Project.new(PROJECT_PATH)

main = project.main_group
app_group     = main.new_group('Sources/App', 'Sources/App')
shared_group  = main.new_group('Sources/Shared', 'Sources/Shared')
test_group    = main.new_group('Tests', 'Tests')
ui_test_group = main.new_group('UITests', 'UITests')
res_group     = main.new_group('Sources/App/Resources', 'Sources/App/Resources')
config_group  = main.new_group('Config', 'Config')

# ---------------------------------------------------------------------------
# Targets
# ---------------------------------------------------------------------------
app_target = project.new_target(:application, PROJECT_NAME, :ios, '17.0')
test_target = project.new_target(:unit_test, "#{PROJECT_NAME}Tests", :ios, '17.0')
# xcodeproj 1.25.1 对 :unit_test 不会自动写入 productTypeIdentifier，
# 会导致 "Required key 'productTypeIdentifier' is missing" PIF 加载失败。
test_target.product_type = 'com.apple.product-type.bundle.unit-test'
ui_test_target = project.new_target(:ui_test, "#{PROJECT_NAME}UITests", :ios, '17.0')
ui_test_target.product_type = 'com.apple.product-type.bundle.ui-testing'

# ---------------------------------------------------------------------------
# Swift 源文件收集
# ---------------------------------------------------------------------------
def collect_swift(dir)
  return [] unless Dir.exist?(dir)
  files = []
  Find.find(dir) { |p| files << p if File.file?(p) && p.end_with?('.swift') }
  files.sort
end

app_swift = collect_swift(APP_SOURCES)
shared_swift = collect_swift(SHARED_SOURCES)

app_swift.each do |path|
  ref = app_group.new_file(path)
  app_target.source_build_phase.add_file_reference(ref)
end

# Shared 源文件（自定义 INIntent 子类等）编入主 App。
shared_swift.each do |path|
  ref = shared_group.new_file(path)
  app_target.source_build_phase.add_file_reference(ref)
end

test_swift = collect_swift(TESTS_SOURCES)
test_swift.each do |path|
  ref = test_group.new_file(path)
  test_target.source_build_phase.add_file_reference(ref)
end

collect_swift(UI_TESTS_SOURCES).each do |path|
  ui_test_target.source_build_phase.add_file_reference(ui_test_group.new_file(path))
end

# ---------------------------------------------------------------------------
# 资源：Assets.xcassets（App target, resources 阶段）
# ---------------------------------------------------------------------------
assets_path = File.join(RESOURCES_DIR, 'Assets.xcassets')
if File.exist?(assets_path)
  assets_ref = res_group.new_file(assets_path)
  assets_ref.last_known_file_type = 'folder.assetcatalog'
  app_target.resources_build_phase.add_file_reference(assets_ref)
end

# ---------------------------------------------------------------------------
# DecorateHelper.intentdefinition：若存在于资源目录，则编入 App target 的
# sources 阶段（纯代码模式下本文件不存在，下面分支会被跳过）。
# ---------------------------------------------------------------------------
intentdef_path = File.join(RESOURCES_DIR, 'DecorateHelper.intentdefinition')
intentdef_ref = nil
if File.exist?(intentdef_path)
  intentdef_ref = res_group.new_file(intentdef_path)
  intentdef_ref.last_known_file_type = 'file.intentdefinition'
  app_target.source_build_phase.add_file_reference(intentdef_ref)
end

# ---------------------------------------------------------------------------
# 系统框架
# ---------------------------------------------------------------------------
APP_FRAMEWORKS = %w[
  SwiftUI.framework RealityKit.framework ARKit.framework AppIntents.framework
  UniformTypeIdentifiers.framework Combine.framework
  Photos.framework UIKit.framework Foundation.framework CoreImage.framework CoreLocation.framework
].freeze

def link_frameworks(project, target, names)
  names.each do |name|
    ref = project.frameworks_group.new_file("System/Library/Frameworks/#{name}", 'SDKROOT')
    target.frameworks_build_phase.add_file_reference(ref)
  end
end

link_frameworks(project, app_target, APP_FRAMEWORKS)

# 单元测试 target 依赖主 App，并通过 TEST_HOST 访问其内部符号。
test_target.add_dependency(app_target)
ui_test_target.add_dependency(app_target)
project.root_object.attributes['TargetAttributes'] ||= {}
project.root_object.attributes['TargetAttributes'][ui_test_target.uuid] = { 'TestTargetID' => app_target.uuid }
ui_test_target.build_configurations.each do |cfg|
  cfg.build_settings.merge!(
    'SWIFT_VERSION' => '6.0',
    'TARGETED_DEVICE_FAMILY' => '1,2',
    'GENERATE_INFOPLIST_FILE' => 'YES',
    'PRODUCT_BUNDLE_IDENTIFIER' => "#{APP_BUNDLE_ID}.uitests",
    'TEST_TARGET_NAME' => PROJECT_NAME
  )
end

# ---------------------------------------------------------------------------
# Build Settings
# ---------------------------------------------------------------------------
def apply_settings(target, bundle_id, plist, extra = {})
  target.build_configuration_list.build_configurations.each do |cfg|
    cfg.build_settings.merge!(
      'SWIFT_VERSION' => '6.0',
      'IPHONEOS_DEPLOYMENT_TARGET' => '17.0',
      'TARGETED_DEVICE_FAMILY' => '1,2',
      'GENERATE_INFOPLIST_FILE' => 'NO',
      'INFOPLIST_FILE' => plist,
      'PRODUCT_BUNDLE_IDENTIFIER' => bundle_id,
      'CODE_SIGN_STYLE' => 'Automatic',
      'CURRENT_PROJECT_VERSION' => '1',
      'MARKETING_VERSION' => '1.0',
      'ENABLE_BITCODE' => 'NO',
      'SWIFT_EMIT_LOC_STRINGS' => 'YES',
      'ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME' => 'AccentColor'
    )
    cfg.build_settings.merge!(extra)
  end
end

apply_settings(app_target, APP_BUNDLE_ID, APP_PLIST)

# 单元测试 target：自动生成 Info.plist，挂载到主 App 做 @testable import。
test_target.build_configuration_list.build_configurations.each do |cfg|
  cfg.build_settings.merge!(
    'SWIFT_VERSION' => '6.0',
    'IPHONEOS_DEPLOYMENT_TARGET' => '17.0',
    'TARGETED_DEVICE_FAMILY' => '1,2',
    'GENERATE_INFOPLIST_FILE' => 'YES',
    'PRODUCT_BUNDLE_IDENTIFIER' => "#{APP_BUNDLE_ID}.tests",
    'CODE_SIGN_STYLE' => 'Automatic',
    'CURRENT_PROJECT_VERSION' => '1',
    'MARKETING_VERSION' => '1.0',
    'ENABLE_BITCODE' => 'NO',
    'SWIFT_EMIT_LOC_STRINGS' => 'YES',
    'TEST_HOST' => "$(BUILT_PRODUCTS_DIR)/#{PROJECT_NAME}.app/#{PROJECT_NAME}",
    'BUNDLE_LOADER' => '$(TEST_HOST)',
    'ONLY_ACTIVE_ARCH' => 'YES'
  )
end

project.save

# ---------------------------------------------------------------------------
# 共享 Scheme（含 Test action，使 xcodebuild test 与 Xcode 内运行测试可用）。
scheme = Xcodeproj::XCScheme.new
scheme.configure_with_targets(app_target, test_target, launch_target: true)
scheme.add_test_target(ui_test_target)
scheme.save_as(PROJECT_PATH, PROJECT_NAME, true)
puts "[generate_xcodeproj] 已生成 #{PROJECT_PATH}"
