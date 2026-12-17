import 'package:fluffy_file_tree/fluffy_file_tree.dart';

/// Sample data, since a browser cannot list folders: this package's own
/// files, with their sizes.
(FileTreeSource, String) openSource(List<String> args) {
  final source = MemoryTreeSource({
    '.gitignore': _bytes(132),
    '.pubignore': _bytes(200),
    'CHANGELOG.md': _bytes(517),
    'LICENSE': _bytes(1067),
    'README.md': _bytes(14456),
    'analysis_options.yaml': _bytes(530),
    'benchmark': {'tree_benchmark.dart': _bytes(3461)},
    'doc': {'design.md': _bytes(10270)},
    'example': {
      '.gitignore': _bytes(746),
      '.metadata': _bytes(1706),
      'README.md': _bytes(540),
      'analysis_options.yaml': _bytes(170),
      'android': {
        '.gitignore': _bytes(253),
        'app': {
          'build.gradle.kts': _bytes(1798),
          'src': {
            'debug': {'AndroidManifest.xml': _bytes(378)},
            'main': {
              'AndroidManifest.xml': _bytes(2212),
              'kotlin': {
                'io': {
                  'sofluffy': {
                    'fluffy_file_tree_example': {
                      'MainActivity.kt': _bytes(138),
                    },
                  },
                },
              },
              'res': {
                'drawable-v21': {'launch_background.xml': _bytes(438)},
                'drawable': {'launch_background.xml': _bytes(434)},
                'mipmap-hdpi': {'ic_launcher.png': _bytes(544)},
                'mipmap-mdpi': {'ic_launcher.png': _bytes(442)},
                'mipmap-xhdpi': {'ic_launcher.png': _bytes(721)},
                'mipmap-xxhdpi': {'ic_launcher.png': _bytes(1031)},
                'mipmap-xxxhdpi': {'ic_launcher.png': _bytes(1443)},
                'values-night': {'styles.xml': _bytes(995)},
                'values': {'styles.xml': _bytes(996)},
              },
            },
            'profile': {'AndroidManifest.xml': _bytes(378)},
          },
        },
        'build.gradle.kts': _bytes(537),
        'gradle.properties': _bytes(300),
        'gradle': {
          'wrapper': {'gradle-wrapper.properties': _bytes(202)},
        },
        'settings.gradle.kts': _bytes(771),
      },
      'ios': {
        '.gitignore': _bytes(569),
        'Flutter': {
          'AppFrameworkInfo.plist': _bytes(720),
          'Debug.xcconfig': _bytes(30),
          'Release.xcconfig': _bytes(30),
        },
        'Runner.xcodeproj': {
          'project.pbxproj': _bytes(25815),
          'project.xcworkspace': {
            'contents.xcworkspacedata': _bytes(135),
            'xcshareddata': {
              'IDEWorkspaceChecks.plist': _bytes(238),
              'WorkspaceSettings.xcsettings': _bytes(226),
            },
          },
          'xcshareddata': {
            'xcschemes': {'Runner.xcscheme': _bytes(4717)},
          },
        },
        'Runner.xcworkspace': {
          'contents.xcworkspacedata': _bytes(152),
          'xcshareddata': {
            'IDEWorkspaceChecks.plist': _bytes(238),
            'WorkspaceSettings.xcsettings': _bytes(226),
          },
        },
        'Runner': {
          'AppDelegate.swift': _bytes(539),
          'Assets.xcassets': {
            'AppIcon.appiconset': {
              'Contents.json': _bytes(2519),
              'Icon-App-1024x1024@1x.png': _bytes(10932),
              'Icon-App-20x20@1x.png': _bytes(295),
              'Icon-App-20x20@2x.png': _bytes(406),
              'Icon-App-20x20@3x.png': _bytes(450),
              'Icon-App-29x29@1x.png': _bytes(282),
              'Icon-App-29x29@2x.png': _bytes(462),
              'Icon-App-29x29@3x.png': _bytes(704),
              'Icon-App-40x40@1x.png': _bytes(406),
              'Icon-App-40x40@2x.png': _bytes(586),
              'Icon-App-40x40@3x.png': _bytes(862),
              'Icon-App-60x60@2x.png': _bytes(862),
              'Icon-App-60x60@3x.png': _bytes(1674),
              'Icon-App-76x76@1x.png': _bytes(762),
              'Icon-App-76x76@2x.png': _bytes(1226),
              'Icon-App-83.5x83.5@2x.png': _bytes(1418),
            },
            'LaunchImage.imageset': {
              'Contents.json': _bytes(391),
              'LaunchImage.png': _bytes(68),
              'LaunchImage@2x.png': _bytes(68),
              'LaunchImage@3x.png': _bytes(68),
              'README.md': _bytes(336),
            },
          },
          'Base.lproj': {
            'LaunchScreen.storyboard': _bytes(2377),
            'Main.storyboard': _bytes(1605),
          },
          'Info.plist': _bytes(2246),
          'Runner-Bridging-Header.h': _bytes(38),
          'SceneDelegate.swift': _bytes(76),
        },
        'RunnerTests': {'RunnerTests.swift': _bytes(289)},
      },
      'lib': {
        'main.dart': _bytes(10133),
        'source.dart': _bytes(64),
        'source_io.dart': _bytes(395),
        'source_web.dart': _bytes(656),
      },
      'linux': {
        '.gitignore': _bytes(18),
        'CMakeLists.txt': _bytes(4792),
        'flutter': {
          'CMakeLists.txt': _bytes(2815),
          'generated_plugin_registrant.cc': _bytes(161),
          'generated_plugin_registrant.h': _bytes(303),
          'generated_plugins.cmake': _bytes(739),
        },
        'runner': {
          'CMakeLists.txt': _bytes(974),
          'main.cc': _bytes(180),
          'my_application.cc': _bytes(4844),
          'my_application.h': _bytes(451),
        },
      },
      'macos': {
        '.gitignore': _bytes(89),
        'Flutter': {
          'Flutter-Debug.xcconfig': _bytes(48),
          'Flutter-Release.xcconfig': _bytes(48),
          'GeneratedPluginRegistrant.swift': _bytes(147),
        },
        'Runner.xcodeproj': {
          'project.pbxproj': _bytes(28053),
          'project.xcworkspace': {
            'xcshareddata': {'IDEWorkspaceChecks.plist': _bytes(238)},
          },
          'xcshareddata': {
            'xcschemes': {'Runner.xcscheme': _bytes(4650)},
          },
        },
        'Runner.xcworkspace': {
          'contents.xcworkspacedata': _bytes(152),
          'xcshareddata': {'IDEWorkspaceChecks.plist': _bytes(238)},
        },
        'Runner': {
          'AppDelegate.swift': _bytes(311),
          'Assets.xcassets': {
            'AppIcon.appiconset': {
              'Contents.json': _bytes(1291),
              'app_icon_1024.png': _bytes(102994),
              'app_icon_128.png': _bytes(5680),
              'app_icon_16.png': _bytes(520),
              'app_icon_256.png': _bytes(14142),
              'app_icon_32.png': _bytes(1066),
              'app_icon_512.png': _bytes(36406),
              'app_icon_64.png': _bytes(2218),
            },
          },
          'Base.lproj': {'MainMenu.xib': _bytes(23729)},
          'Configs': {
            'AppInfo.xcconfig': _bytes(632),
            'Debug.xcconfig': _bytes(77),
            'Release.xcconfig': _bytes(79),
            'Warnings.xcconfig': _bytes(580),
          },
          'DebugProfile.entitlements': _bytes(348),
          'Info.plist': _bytes(1060),
          'MainFlutterWindow.swift': _bytes(388),
          'Release.entitlements': _bytes(240),
        },
        'RunnerTests': {'RunnerTests.swift': _bytes(294)},
      },
      'pubspec.yaml': _bytes(304),
      'web': {
        'favicon.png': _bytes(917),
        'icons': {
          'Icon-192.png': _bytes(5292),
          'Icon-512.png': _bytes(8252),
          'Icon-maskable-192.png': _bytes(5594),
          'Icon-maskable-512.png': _bytes(20998),
        },
        'index.html': _bytes(2138),
        'manifest.json': _bytes(944),
      },
      'windows': {
        '.gitignore': _bytes(291),
        'CMakeLists.txt': _bytes(4187),
        'flutter': {
          'CMakeLists.txt': _bytes(3742),
          'generated_plugin_registrant.cc': _bytes(164),
          'generated_plugin_registrant.h': _bytes(302),
          'generated_plugins.cmake': _bytes(743),
        },
        'runner': {
          'CMakeLists.txt': _bytes(1796),
          'Runner.rc': _bytes(3093),
          'flutter_window.cpp': _bytes(2122),
          'flutter_window.h': _bytes(928),
          'main.cpp': _bytes(1277),
          'resource.h': _bytes(432),
          'resources': {'app_icon.ico': _bytes(33772)},
          'runner.exe.manifest': _bytes(602),
          'utils.cpp': _bytes(2168),
          'utils.h': _bytes(672),
          'win32_window.cpp': _bytes(8534),
          'win32_window.h': _bytes(3522),
        },
      },
    },
    'lib': {
      'fluffy_file_tree.dart': _bytes(786),
      'io.dart': _bytes(5184),
      'src': {
        'controller.dart': _bytes(24829),
        'drag.dart': _bytes(4408),
        'edit.dart': _bytes(1247),
        'entry.dart': _bytes(2710),
        'icons.dart': _bytes(4448),
        'name_field.dart': _bytes(5331),
        'natural.dart': _bytes(1848),
        'node.dart': _bytes(3276),
        'row.dart': _bytes(12719),
        'source.dart': _bytes(5865),
        'sticky.dart': _bytes(2189),
        'theme.dart': _bytes(10246),
        'view.dart': _bytes(11973),
        'view_keys.dart': _bytes(6815),
        'view_pointer.dart': _bytes(7793),
        'view_row.dart': _bytes(5140),
        'view_sticky.dart': _bytes(2493),
      },
    },
    'pubspec.yaml': _bytes(943),
    'test': {
      'controller_test.dart': _bytes(14141),
      'io_test.dart': _bytes(3290),
      'view_test.dart': _bytes(18488),
    },
  });
  return (source, '/');
}

/// Stand-in contents: the memory source sizes a file by its text.
String _bytes(int count) => ' ' * count;
