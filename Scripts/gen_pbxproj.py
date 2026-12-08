#!/usr/bin/env python3
"""生成 SmallPoints.xcodeproj/project.pbxproj。

工程文件是手写的（不是 Xcode 生成），所以增删源文件时必须同步改这里的
SHARED / PARENT / CHILD 三个列表，再运行一次本脚本，输出可重复。
"""
import hashlib
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent

SHARED = [
    "APIClient.swift",
    "AppBackground.swift",
    "AppConfig.swift",
    "Cards.swift",
    "Components.swift",
    "DayKey.swift",
    "DesignSystem.swift",
    "Glass.swift",
    "Keychain.swift",
    "LoginView.swift",
    "Models.swift",
    "SessionStore.swift",
]
PARENT = [
    "ParentApp.swift",
    "DashboardView.swift",
    "ApprovalView.swift",
    "ManageViews.swift",
    "SettingsView.swift",
    "ParentSheets.swift",
]
CHILD = [
    "ChildApp.swift",
    "ChildHomeView.swift",
    "ChildTasksView.swift",
    "ChildRewardsView.swift",
    "ChildRecordsView.swift",
]

BUNDLE_PARENT = "cn.ruantrix.xiaogongfen.parent"
BUNDLE_CHILD = "cn.ruantrix.xiaogongfen.child"


def uid(seed: str) -> str:
    return hashlib.md5(seed.encode("utf-8")).hexdigest()[:24].upper()


file_refs = []
build_files = {"Parent": [], "Child": []}


def ref(name: str, folder: str) -> str:
    ident = uid("ref/%s/%s" % (folder, name))
    file_refs.append(
        '\t\t%s /* %s */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; '
        'path = %s; sourceTree = "<group>"; };' % (ident, name, name)
    )
    return ident


shared_refs = [(n, ref(n, "Shared")) for n in SHARED]
parent_refs = [(n, ref(n, "Parent")) for n in PARENT]
child_refs = [(n, ref(n, "Child")) for n in CHILD]


def bf(name: str, folder: str, target: str) -> str:
    r = uid("ref/%s/%s" % (folder, name))
    b = uid("bf/%s/%s/%s" % (target, folder, name))
    build_files[target].append(
        '\t\t%s /* %s in Sources */ = {isa = PBXBuildFile; fileRef = %s /* %s */; };'
        % (b, name, r, name)
    )
    return b


parent_sources = [(n, bf(n, "Shared", "Parent")) for n in SHARED]
parent_sources += [(n, bf(n, "Parent", "Parent")) for n in PARENT]
child_sources = [(n, bf(n, "Shared", "Child")) for n in SHARED]
child_sources += [(n, bf(n, "Child", "Child")) for n in CHILD]

parent_assets = uid("ref/Resources/Parent/Assets.xcassets")
child_assets = uid("ref/Resources/Child/Assets.xcassets")
parent_plist = uid("ref/Resources/Parent/Info.plist")
child_plist = uid("ref/Resources/Child/Info.plist")
parent_assets_bf = uid("bf/Assets/Parent")
child_assets_bf = uid("bf/Assets/Child")

GROUPS = {
    k: uid("group/" + k)
    for k in (
        "Main",
        "Shared",
        "Parent",
        "Child",
        "Resources",
        "ResourcesParent",
        "ResourcesChild",
        "Products",
    )
}

parent_app_ref = uid("ref/product/Parent.app")
child_app_ref = uid("ref/product/Child.app")
target_parent = uid("target/Parent")
target_child = uid("target/Child")
cfg_proj = uid("cfglist/Project")
cfg_parent = uid("cfglist/Parent")
cfg_child = uid("cfglist/Child")
project_id = uid("project")


def cfg_id(scope: str, name: str) -> str:
    return uid("buildcfg/%s/%s" % (scope, name))


out = []
A = out.append

A("// !$*UTF8*$!")
A("{")
A("\tarchiveVersion = 1;")
A("\tclasses = {")
A("\t};")
A("\tobjectVersion = 56;")
A("\tobjects = {")
A("")

A("/* Begin PBXBuildFile section */")
for line in build_files["Parent"]:
    A(line)
for line in build_files["Child"]:
    A(line)
A(
    '\t\t%s /* Assets.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = %s /* Assets.xcassets */; };'
    % (parent_assets_bf, parent_assets)
)
A(
    '\t\t%s /* Assets.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = %s /* Assets.xcassets */; };'
    % (child_assets_bf, child_assets)
)
A("/* End PBXBuildFile section */")
A("")

A("/* Begin PBXFileReference section */")
for line in file_refs:
    A(line)
A(
    '\t\t%s /* Assets.xcassets */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; '
    'path = Assets.xcassets; sourceTree = "<group>"; };' % parent_assets
)
A(
    '\t\t%s /* Assets.xcassets */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; '
    'path = Assets.xcassets; sourceTree = "<group>"; };' % child_assets
)
A(
    '\t\t%s /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; '
    'path = Info.plist; sourceTree = "<group>"; };' % parent_plist
)
A(
    '\t\t%s /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; '
    'path = Info.plist; sourceTree = "<group>"; };' % child_plist
)
A(
    '\t\t%s /* Parent.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; '
    'includeInIndex = 0; path = Parent.app; sourceTree = BUILT_PRODUCTS_DIR; };' % parent_app_ref
)
A(
    '\t\t%s /* Child.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; '
    'includeInIndex = 0; path = Child.app; sourceTree = BUILT_PRODUCTS_DIR; };' % child_app_ref
)
A("/* End PBXFileReference section */")
A("")

A("/* Begin PBXFrameworksBuildPhase section */")
for name in ("Parent", "Child"):
    A("\t\t%s /* Frameworks */ = {" % uid("phase/%s/frameworks" % name))
    A("\t\t\tisa = PBXFrameworksBuildPhase;")
    A("\t\t\tbuildActionMask = 2147483647;")
    A("\t\t\tfiles = (")
    A("\t\t\t);")
    A("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    A("\t\t};")
A("/* End PBXFrameworksBuildPhase section */")
A("")

A("/* Begin PBXGroup section */")
A("\t\t%s = {" % GROUPS["Main"])
A("\t\t\tisa = PBXGroup;")
A("\t\t\tchildren = (")
A("\t\t\t\t%s /* Shared */," % GROUPS["Shared"])
A("\t\t\t\t%s /* Parent */," % GROUPS["Parent"])
A("\t\t\t\t%s /* Child */," % GROUPS["Child"])
A("\t\t\t\t%s /* Resources */," % GROUPS["Resources"])
A("\t\t\t\t%s /* Products */," % GROUPS["Products"])
A("\t\t\t);")
A('\t\t\tsourceTree = "<group>";')
A("\t\t};")


def group(key, path, children, comment):
    A("\t\t%s /* %s */ = {" % (GROUPS[key], comment))
    A("\t\t\tisa = PBXGroup;")
    A("\t\t\tchildren = (")
    for c in children:
        A("\t\t\t\t%s," % c)
    A("\t\t\t);")
    if path:
        A("\t\t\tpath = %s;" % path)
    A('\t\t\tsourceTree = "<group>";')
    A("\t\t};")


group("Shared", "Shared", ["%s /* %s */" % (i, n) for n, i in shared_refs], "Shared")
group("Parent", "Parent", ["%s /* %s */" % (i, n) for n, i in parent_refs], "Parent")
group("Child", "Child", ["%s /* %s */" % (i, n) for n, i in child_refs], "Child")
group(
    "Resources",
    "Resources",
    [
        "%s /* Parent */" % GROUPS["ResourcesParent"],
        "%s /* Child */" % GROUPS["ResourcesChild"],
    ],
    "Resources",
)
group(
    "ResourcesParent",
    "Parent",
    ["%s /* Info.plist */" % parent_plist, "%s /* Assets.xcassets */" % parent_assets],
    "Parent",
)
group(
    "ResourcesChild",
    "Child",
    ["%s /* Info.plist */" % child_plist, "%s /* Assets.xcassets */" % child_assets],
    "Child",
)
group(
    "Products",
    None,
    ["%s /* Parent.app */" % parent_app_ref, "%s /* Child.app */" % child_app_ref],
    "Products",
)
A("/* End PBXGroup section */")
A("")

A("/* Begin PBXNativeTarget section */")
for name, prod in (("Parent", parent_app_ref), ("Child", child_app_ref)):
    tgt = uid("target/" + name)
    src_ph = uid("phase/%s/sources" % name)
    fw_ph = uid("phase/%s/frameworks" % name)
    res_ph = uid("phase/%s/resources" % name)
    A("\t\t%s /* %s */ = {" % (tgt, name))
    A("\t\t\tisa = PBXNativeTarget;")
    A(
        '\t\t\tbuildConfigurationList = %s /* Build configuration list for PBXNativeTarget "%s" */;'
        % (uid("cfglist/" + name), name)
    )
    A("\t\t\tbuildPhases = (")
    A("\t\t\t\t%s /* Sources */," % src_ph)
    A("\t\t\t\t%s /* Frameworks */," % fw_ph)
    A("\t\t\t\t%s /* Resources */," % res_ph)
    A("\t\t\t);")
    A("\t\t\tbuildRules = (")
    A("\t\t\t);")
    A("\t\t\tdependencies = (")
    A("\t\t\t);")
    A("\t\t\tname = %s;" % name)
    A("\t\t\tproductName = %s;" % name)
    A("\t\t\tproductReference = %s /* %s.app */;" % (prod, name))
    A('\t\t\tproductType = "com.apple.product-type.application";')
    A("\t\t};")
A("/* End PBXNativeTarget section */")
A("")

A("/* Begin PBXProject section */")
A("\t\t%s /* Project object */ = {" % project_id)
A("\t\t\tisa = PBXProject;")
A("\t\t\tattributes = {")
A("\t\t\t\tBuildIndependentTargetsInParallel = 1;")
A("\t\t\t\tLastSwiftUpdateCheck = 2600;")
A("\t\t\t\tLastUpgradeCheck = 2600;")
A("\t\t\t\tTargetAttributes = {")
A("\t\t\t\t\t%s = {" % target_parent)
A("\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;")
A("\t\t\t\t\t};")
A("\t\t\t\t\t%s = {" % target_child)
A("\t\t\t\t\t\tCreatedOnToolsVersion = 26.0;")
A("\t\t\t\t\t};")
A("\t\t\t\t};")
A("\t\t\t};")
A(
    '\t\t\tbuildConfigurationList = %s /* Build configuration list for PBXProject "SmallPoints" */;'
    % cfg_proj
)
A('\t\t\tcompatibilityVersion = "Xcode 14.0";')
A("\t\t\tdevelopmentRegion = zh_CN;")
A("\t\t\thasScannedForEncodings = 0;")
A("\t\t\tknownRegions = (")
A("\t\t\t\tzh_CN,")
A("\t\t\t\ten,")
A("\t\t\t\tBase,")
A("\t\t\t);")
A("\t\t\tmainGroup = %s;" % GROUPS["Main"])
A("\t\t\tproductRefGroup = %s /* Products */;" % GROUPS["Products"])
A('\t\t\tprojectDirPath = "";')
A('\t\t\tprojectRoot = "";')
A("\t\t\ttargets = (")
A("\t\t\t\t%s /* Parent */," % target_parent)
A("\t\t\t\t%s /* Child */," % target_child)
A("\t\t\t);")
A("\t\t};")
A("/* End PBXProject section */")
A("")

A("/* Begin PBXResourcesBuildPhase section */")
for name in ("Parent", "Child"):
    ph = uid("phase/%s/resources" % name)
    bfid = parent_assets_bf if name == "Parent" else child_assets_bf
    A("\t\t%s /* Resources */ = {" % ph)
    A("\t\t\tisa = PBXResourcesBuildPhase;")
    A("\t\t\tbuildActionMask = 2147483647;")
    A("\t\t\tfiles = (")
    A("\t\t\t\t%s /* Assets.xcassets in Resources */," % bfid)
    A("\t\t\t);")
    A("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    A("\t\t};")
A("/* End PBXResourcesBuildPhase section */")
A("")

A("/* Begin PBXSourcesBuildPhase section */")
for name, sources in (("Parent", parent_sources), ("Child", child_sources)):
    ph = uid("phase/%s/sources" % name)
    A("\t\t%s /* Sources */ = {" % ph)
    A("\t\t\tisa = PBXSourcesBuildPhase;")
    A("\t\t\tbuildActionMask = 2147483647;")
    A("\t\t\tfiles = (")
    for n, b in sources:
        A("\t\t\t\t%s /* %s in Sources */," % (b, n))
    A("\t\t\t);")
    A("\t\t\trunOnlyForDeploymentPostprocessing = 0;")
    A("\t\t};")
A("/* End PBXSourcesBuildPhase section */")
A("")

PROJ_DEBUG = [
    ("ALWAYS_SEARCH_USER_PATHS", "NO"),
    ("CLANG_ANALYZER_NONNULL", "YES"),
    ("CLANG_ANALYZER_NUMBER_OBJECT_CONVERSION", "YES"),
    ("CLANG_ENABLE_MODULES", "YES"),
    ("CLANG_ENABLE_OBJC_ARC", "YES"),
    ("CLANG_WARN_BLOCK_CAPTURE_AUTORELEASING", "YES"),
    ("CLANG_WARN_BOOL_CONVERSION", "YES"),
    ("CLANG_WARN_COMMA", "YES"),
    ("CLANG_WARN_CONSTANT_CONVERSION", "YES"),
    ("CLANG_WARN_DEPRECATED_OBJC_IMPLEMENTATIONS", "YES"),
    ("CLANG_WARN_DIRECT_OBJC_ISA_USAGE", "YES_ERROR"),
    ("CLANG_WARN_DOCUMENTATION_COMMENTS", "YES"),
    ("CLANG_WARN_EMPTY_BODY", "YES"),
    ("CLANG_WARN_ENUM_CONVERSION", "YES"),
    ("CLANG_WARN_INFINITE_RECURSION", "YES"),
    ("CLANG_WARN_INT_CONVERSION", "YES"),
    ("CLANG_WARN_NON_LITERAL_NULL_CONVERSION", "YES"),
    ("CLANG_WARN_OBJC_IMPLICIT_RETAIN_SELF", "YES"),
    ("CLANG_WARN_OBJC_LITERAL_CONVERSION", "YES"),
    ("CLANG_WARN_OBJC_ROOT_CLASS", "YES_ERROR"),
    ("CLANG_WARN_QUOTED_INCLUDE_IN_FRAMEWORK_HEADER", "YES"),
    ("CLANG_WARN_RANGE_LOOP_ANALYSIS", "YES"),
    ("CLANG_WARN_STRICT_PROTOTYPES", "YES"),
    ("CLANG_WARN_SUSPICIOUS_MOVE", "YES"),
    ("CLANG_WARN_UNGUARDED_AVAILABILITY", "YES_AGGRESSIVE"),
    ("CLANG_WARN_UNREACHABLE_CODE", "YES"),
    ("CLANG_WARN__DUPLICATE_METHOD_MATCH", "YES"),
    ("COPY_PHASE_STRIP", "NO"),
    ("DEBUG_INFORMATION_FORMAT", "dwarf"),
    ("ENABLE_STRICT_OBJC_MSGSEND", "YES"),
    ("ENABLE_TESTABILITY", "YES"),
    ("GCC_C_LANGUAGE_STANDARD", "gnu17"),
    ("GCC_DYNAMIC_NO_PIC", "NO"),
    ("GCC_NO_COMMON_BLOCKS", "YES"),
    ("GCC_OPTIMIZATION_LEVEL", "0"),
    ("GCC_PREPROCESSOR_DEFINITIONS", '("DEBUG=1", "$(inherited)")'),
    ("GCC_WARN_64_TO_32_BIT_CONVERSION", "YES"),
    ("GCC_WARN_ABOUT_RETURN_TYPE", "YES_ERROR"),
    ("GCC_WARN_UNDECLARED_SELECTOR", "YES"),
    ("GCC_WARN_UNINITIALIZED_AUTOS", "YES_AGGRESSIVE"),
    ("GCC_WARN_UNUSED_FUNCTION", "YES"),
    ("GCC_WARN_UNUSED_VARIABLE", "YES"),
    ("IPHONEOS_DEPLOYMENT_TARGET", "17.0"),
    ("MTL_ENABLE_DEBUG_INFO", "INCLUDE_SOURCE"),
    ("MTL_FAST_MATH", "YES"),
    ("ONLY_ACTIVE_ARCH", "YES"),
    ("SDKROOT", "iphoneos"),
    ("SWIFT_ACTIVE_COMPILATION_CONDITIONS", '"DEBUG $(inherited)"'),
    ("SWIFT_OPTIMIZATION_LEVEL", '"-Onone"'),
    ("SWIFT_VERSION", "5.0"),
]

PROJ_RELEASE = []
for key, value in PROJ_DEBUG:
    if key == "DEBUG_INFORMATION_FORMAT":
        PROJ_RELEASE.append((key, '"dwarf-with-dsym"'))
    elif key == "ENABLE_TESTABILITY":
        PROJ_RELEASE.append((key, "NO"))
    elif key == "MTL_ENABLE_DEBUG_INFO":
        PROJ_RELEASE.append((key, "NO"))
    elif key == "GCC_OPTIMIZATION_LEVEL":
        PROJ_RELEASE.append((key, "s"))
    elif key == "SWIFT_ACTIVE_COMPILATION_CONDITIONS":
        PROJ_RELEASE.append((key, '"$(inherited)"'))
    elif key == "SWIFT_OPTIMIZATION_LEVEL":
        PROJ_RELEASE.append((key, '"-O"'))
    else:
        PROJ_RELEASE.append((key, value))
PROJ_RELEASE.append(("ENABLE_NS_ASSERTIONS", "NO"))
PROJ_RELEASE.append(("SWIFT_COMPILATION_MODE", "wholemodule"))
PROJ_RELEASE.append(("VALIDATE_PRODUCT", "YES"))


def target_settings(bundle: str, plist: str):
    return [
        ("ASSETCATALOG_COMPILER_APPICON_NAME", "AppIcon"),
        ("ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME", "AccentColor"),
        ("CODE_SIGN_IDENTITY", '"-"'),
        ("CODE_SIGN_STYLE", "Manual"),
        ("CURRENT_PROJECT_VERSION", "1"),
        ("DEVELOPMENT_TEAM", '""'),
        ("ENABLE_PREVIEWS", "YES"),
        ("GENERATE_INFOPLIST_FILE", "NO"),
        ("INFOPLIST_FILE", plist),
        ("IPHONEOS_DEPLOYMENT_TARGET", "17.0"),
        ("LD_RUNPATH_SEARCH_PATHS", '("$(inherited)", "@executable_path/Frameworks")'),
        ("MARKETING_VERSION", "1.0.0"),
        ("PRODUCT_BUNDLE_IDENTIFIER", bundle),
        ("PRODUCT_NAME", '"$(TARGET_NAME)"'),
        ("SUPPORTS_MACCATALYST", "NO"),
        ("SWIFT_EMIT_LOC_STRINGS", "YES"),
        ("SWIFT_VERSION", "5.0"),
        ("TARGETED_DEVICE_FAMILY", '"1,2"'),
    ]


CONFIGS = [
    ("Project", "Debug", PROJ_DEBUG),
    ("Project", "Release", PROJ_RELEASE),
    ("Parent", "Debug", target_settings(BUNDLE_PARENT, "Resources/Parent/Info.plist")),
    ("Parent", "Release", target_settings(BUNDLE_PARENT, "Resources/Parent/Info.plist")),
    ("Child", "Debug", target_settings(BUNDLE_CHILD, "Resources/Child/Info.plist")),
    ("Child", "Release", target_settings(BUNDLE_CHILD, "Resources/Child/Info.plist")),
]

A("/* Begin XCBuildConfiguration section */")
for scope, name, lines in CONFIGS:
    A("\t\t%s /* %s */ = {" % (cfg_id(scope, name), name))
    A("\t\t\tisa = XCBuildConfiguration;")
    A("\t\t\tbuildSettings = {")
    for key, value in lines:
        A("\t\t\t\t%s = %s;" % (key, value))
    A("\t\t\t};")
    A("\t\t\tname = %s;" % name)
    A("\t\t};")
A("/* End XCBuildConfiguration section */")
A("")

A("/* Begin XCConfigurationList section */")
for scope, label, comment in (
    ("Project", cfg_proj, 'Build configuration list for PBXProject "SmallPoints"'),
    ("Parent", cfg_parent, 'Build configuration list for PBXNativeTarget "Parent"'),
    ("Child", cfg_child, 'Build configuration list for PBXNativeTarget "Child"'),
):
    A("\t\t%s /* %s */ = {" % (label, comment))
    A("\t\t\tisa = XCConfigurationList;")
    A("\t\t\tbuildConfigurations = (")
    A("\t\t\t\t%s /* Debug */," % cfg_id(scope, "Debug"))
    A("\t\t\t\t%s /* Release */," % cfg_id(scope, "Release"))
    A("\t\t\t);")
    A("\t\t\tdefaultConfigurationIsVisible = 0;")
    A("\t\t\tdefaultConfigurationName = Release;")
    A("\t\t};")
A("/* End XCConfigurationList section */")
A("")
A("\t};")
A("\trootObject = %s /* Project object */;" % project_id)
A("}")

text = "\n".join(out) + "\n"
target = ROOT / "SmallPoints.xcodeproj" / "project.pbxproj"
target.parent.mkdir(parents=True, exist_ok=True)
target.write_text(text, encoding="utf-8")
print("wrote %s (%d bytes, %d lines)" % (target, len(text.encode("utf-8")), text.count("\n")))
