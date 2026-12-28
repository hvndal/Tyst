#!/usr/bin/env python3
"""Generates Tyst.xcodeproj. Folders are synchronised, so adding a Swift file
or an asset to App/, Shared/, Widgets/ or AppTests/ needs no project edit."""
import hashlib, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent

def uid(key): return hashlib.sha1(key.encode()).hexdigest()[:24].upper()

def q(value):
    if isinstance(value, str):
        if value and all(c.isalnum() or c in "_./" for c in value): return value
        return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'
    return value

def emit(value, depth=2):
    pad = "\t" * depth
    if isinstance(value, dict):
        inner = "".join(f"{pad}\t{q(k)} = {emit(v, depth + 1)};\n" for k, v in value.items())
        return "{\n" + inner + pad + "}"
    if isinstance(value, list):
        inner = "".join(f"{pad}\t{emit(v, depth + 1)},\n" for v in value)
        return "(\n" + inner + pad + ")"
    return q(str(value))

objects = {}
def add(key, **fields):
    objects[uid(key)] = fields
    return uid(key)

folders = {name: add("folder." + name, isa="PBXFileSystemSynchronizedRootGroup", path=name, sourceTree="<group>")
           for name in ("App", "Shared", "Widgets", "AppTests")}
package = add("package", isa="XCLocalSwiftPackageReference", relativePath="Packages")

def product_ref(key, path, kind):
    return add(key, isa="PBXFileReference", explicitFileType=kind, includeInIndex="0", path=path,
               sourceTree="BUILT_PRODUCTS_DIR")

app_product = product_ref("product.app", "Tyst.app", "wrapper.application")
widget_product = product_ref("product.widgets", "TystWidgetsExtension.appex", "wrapper.app-extension")
test_product = product_ref("product.tests", "TystTests.xctest", "wrapper.cfbundle")

def package_products(target, names):
    deps, files = [], []
    for name in names:
        dep = add(f"{target}.dep.{name}", isa="XCSwiftPackageProductDependency", package=package, productName=name)
        deps.append(dep)
        files.append(add(f"{target}.link.{name}", isa="PBXBuildFile", productRef=dep))
    return deps, files

def phases(target, link_files):
    return [
        add(f"{target}.sources", isa="PBXSourcesBuildPhase", buildActionMask="2147483647", files=[], runOnlyForDeploymentPostprocessing="0"),
        add(f"{target}.frameworks", isa="PBXFrameworksBuildPhase", buildActionMask="2147483647", files=link_files, runOnlyForDeploymentPostprocessing="0"),
        add(f"{target}.resources", isa="PBXResourcesBuildPhase", buildActionMask="2147483647", files=[], runOnlyForDeploymentPostprocessing="0"),
    ]

def configs(key, common, debug=None, release=None):
    out = []
    for name, extra in (("Debug", debug or {}), ("Release", release or {})):
        out.append(add(f"{key}.{name}", isa="XCBuildConfiguration", name=name, buildSettings={**common, **extra}))
    return add(f"{key}.configs", isa="XCConfigurationList", buildConfigurations=out,
               defaultConfigurationIsVisible="0", defaultConfigurationName="Release")

base = {
    "CLANG_ENABLE_MODULES": "YES", "CODE_SIGN_STYLE": "Automatic", "CURRENT_PROJECT_VERSION": "1",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES", "GENERATE_INFOPLIST_FILE": "YES", "IPHONEOS_DEPLOYMENT_TARGET": "18.1",
    "MARKETING_VERSION": "1.0", "PRODUCT_NAME": "$(TARGET_NAME)", "SDKROOT": "iphoneos", "SWIFT_VERSION": "6.0",
    "SWIFT_EMIT_LOC_STRINGS": "YES", "TARGETED_DEVICE_FAMILY": "1", "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
}
debug = {"SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)", "SWIFT_OPTIMIZATION_LEVEL": "-Onone",
         "ONLY_ACTIVE_ARCH": "YES", "ENABLE_TESTABILITY": "YES", "DEBUG_INFORMATION_FORMAT": "dwarf",
         "GCC_PREPROCESSOR_DEFINITIONS": ["DEBUG=1", "$(inherited)"]}
release = {"SWIFT_COMPILATION_MODE": "wholemodule", "VALIDATE_PRODUCT": "YES", "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym"}

app_deps, app_links = package_products("app", ["TystCore", "TystDesign", "TystAudio", "TystHealth", "TystStore"])
widget_deps, widget_links = package_products("widgets", ["TystDesign"])
test_deps, test_links = package_products("tests", ["TystCore", "TystAudio", "TystDSP"])

embed_file = add("embed.widgets", isa="PBXBuildFile", fileRef=widget_product, settings={"ATTRIBUTES": ["RemoveHeadersOnCopy"]})
embed_phase = add("app.embed", isa="PBXCopyFilesBuildPhase", buildActionMask="2147483647", dstPath="", dstSubfolderSpec="13",
                  files=[embed_file], name="Embed Foundation Extensions", runOnlyForDeploymentPostprocessing="0")

def dependency(owner, target_id, target_name):
    proxy = add(f"{owner}.proxy.{target_name}", isa="PBXContainerItemProxy", containerPortal=uid("project"),
                proxyType="1", remoteGlobalIDString=target_id, remoteInfo=target_name)
    return add(f"{owner}.on.{target_name}", isa="PBXTargetDependency", target=target_id, targetProxy=proxy)

widgets = add("target.widgets", isa="PBXNativeTarget", name="TystWidgetsExtension", productName="TystWidgetsExtension",
    productReference=widget_product, productType="com.apple.product-type.app-extension",
    buildPhases=phases("widgets", widget_links), buildRules=[], dependencies=[],
    fileSystemSynchronizedGroups=[folders["Widgets"], folders["Shared"]], packageProductDependencies=widget_deps,
    buildConfigurationList=configs("widgets", {**base,
        "PRODUCT_BUNDLE_IDENTIFIER": "com.hvndal.tyst.widgets", "INFOPLIST_FILE": "Config/Widgets-Info.plist",
        "INFOPLIST_KEY_CFBundleDisplayName": "Tyst", "CODE_SIGN_ENTITLEMENTS": "Config/Widgets.entitlements",
        "SKIP_INSTALL": "YES", "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks"],
    }, debug, release))

app = add("target.app", isa="PBXNativeTarget", name="Tyst", productName="Tyst", productReference=app_product,
    productType="com.apple.product-type.application", buildPhases=phases("app", app_links) + [embed_phase], buildRules=[],
    dependencies=[dependency("app", widgets, "TystWidgetsExtension")],
    fileSystemSynchronizedGroups=[folders["App"], folders["Shared"]], packageProductDependencies=app_deps,
    buildConfigurationList=configs("app", {**base,
        "PRODUCT_BUNDLE_IDENTIFIER": "com.hvndal.tyst", "INFOPLIST_FILE": "Config/App-Info.plist",
        "INFOPLIST_KEY_CFBundleDisplayName": "Tyst", "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.healthcare-fitness",
        "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
        "INFOPLIST_KEY_UIRequiresFullScreen": "YES",
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon", "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
        "CODE_SIGN_ENTITLEMENTS": "Config/Tyst.entitlements",
        "LD_RUNPATH_SEARCH_PATHS": ["$(inherited)", "@executable_path/Frameworks"],
    }, debug, release))

tests = add("target.tests", isa="PBXNativeTarget", name="TystTests", productName="TystTests", productReference=test_product,
    productType="com.apple.product-type.bundle.unit-test", buildPhases=phases("tests", test_links), buildRules=[],
    dependencies=[dependency("tests", app, "Tyst")],
    fileSystemSynchronizedGroups=[folders["AppTests"]], packageProductDependencies=test_deps,
    buildConfigurationList=configs("tests", {**base,
        "PRODUCT_BUNDLE_IDENTIFIER": "com.hvndal.tyst.tests", "BUNDLE_LOADER": "$(TEST_HOST)",
        "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/Tyst.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Tyst",
    }, debug, release))

products = add("group.products", isa="PBXGroup", children=[app_product, widget_product, test_product], name="Products", sourceTree="<group>")
main_group = add("group.main", isa="PBXGroup", children=list(folders.values()) + [products], sourceTree="<group>")

add("project", isa="PBXProject", buildConfigurationList=configs("project", {"ALWAYS_SEARCH_USER_PATHS": "NO"}),
    compatibilityVersion="Xcode 15.0", developmentRegion="en", hasScannedForEncodings="0", knownRegions=["en", "Base", "en-GB", "en-CA", "en-AU", "es", "es-419", "fr", "fr-CA", "de", "it", "nl", "sv",
                  "pt-BR", "pt-PT", "ja", "ko"],
    mainGroup=main_group, minimizedProjectReferenceProxies="1", packageReferences=[package], preferredProjectObjectVersion="77",
    productRefGroup=products, projectDirPath="", projectRoot="", targets=[app, widgets, tests],
    attributes={"BuildIndependentTargetsInParallel": "1", "LastSwiftUpdateCheck": "2600", "LastUpgradeCheck": "2600"})

body = "".join(f"\t\t{key} = {emit(fields)};\n" for key, fields in sorted(objects.items(), key=lambda kv: (kv[1]['isa'], kv[0])))
text = ("// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n\tobjectVersion = 77;\n\tobjects = {\n"
        + body + f"\t}};\n\trootObject = {uid('project')};\n}}\n")
project = ROOT / "Tyst.xcodeproj"
(project / "xcshareddata/xcschemes").mkdir(parents=True, exist_ok=True)
(project / "project.pbxproj").write_text(text)

def reference(target, name, product):
    return (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target}" '
            f'BuildableName="{product}" BlueprintName="{name}" ReferencedContainer="container:Tyst.xcodeproj"/>')

app_ref = reference(app, "Tyst", "Tyst.app")
scheme = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{app_ref}</BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
      <Testables>
         <TestableReference skipped="NO">{reference(tests, "TystTests", "TystTests.xctest")}</TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">{app_ref}</BuildableProductRunnable>
      <StoreKitConfigurationFileReference identifier="../../Config/Tyst.storekit"/>
   </LaunchAction>
   <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES">
      <BuildableProductRunnable runnableDebuggingMode="0">{app_ref}</BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration="Debug"/>
   <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
'''
(project / "xcshareddata/xcschemes/Tyst.xcscheme").write_text(scheme)
print("project written:", len(objects), "objects")
