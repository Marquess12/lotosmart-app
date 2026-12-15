"""
Configura automaticamente o projeto Android gerado pelo `flutter create` no GitHub Actions:
- Application ID: br.com.lotosmart.app
- Nome do app: LotoSmart PRO
- Permissões nativas (INTERNET, POST_NOTIFICATIONS, VIBRATE, RECEIVE_BOOT_COMPLETED)
- Core Library Desugaring (exigido pelo flutter_local_notifications)
- Plugin Google Services (Firebase FCM) quando google-services.json existir
- Assinatura Release (Keystore) quando android/key.properties existir
"""
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ANDROID_DIR = ROOT / "android"
APP_DIR = ANDROID_DIR / "app"
MANIFEST_PATH = APP_DIR / "src" / "main" / "AndroidManifest.xml"
GOOGLE_SERVICES_JSON = APP_DIR / "google-services.json"
KEY_PROPERTIES = ANDROID_DIR / "key.properties"

APP_ID = "br.com.lotosmart.app"
APP_LABEL = "LotoSmart PRO"


def configure_manifest():
    text = MANIFEST_PATH.read_text(encoding="utf-8")

    # Ajustar nome exibido no launcher
    text = re.sub(r'android:label="[^"]*"', f'android:label="{APP_LABEL}"', text, count=1)

    # Garantir permissões necessárias antes de <application
    permissions = [
        "android.permission.INTERNET",
        "android.permission.ACCESS_NETWORK_STATE",
        "android.permission.POST_NOTIFICATIONS",
        "android.permission.VIBRATE",
        "android.permission.RECEIVE_BOOT_COMPLETED",
    ]
    perm_lines = []
    for perm in permissions:
        if perm not in text:
            perm_lines.append(f'    <uses-permission android:name="{perm}" />')

    if perm_lines:
        block = "\n".join(perm_lines) + "\n    <application"
        text = text.replace("<application", block, 1)

    # Metadado de canal padrão de notificações FCM dentro de <application>
    meta_channel = (
        '\n        <meta-data\n'
        '            android:name="com.google.firebase.messaging.default_notification_channel_id"\n'
        '            android:value="lotosmart_bets" />\n'
        '        <meta-data\n'
        '            android:name="com.google.firebase.messaging.default_notification_color"\n'
        '            android:resource="@android:color/holo_blue_dark" />\n'
    )
    if "default_notification_channel_id" not in text:
        text = text.replace("</application>", f"{meta_channel}    </application>", 1)

    MANIFEST_PATH.write_text(text, encoding="utf-8")
    print("[OK] AndroidManifest.xml configurado.")


def configure_settings_gradle():
    has_google_services = GOOGLE_SERVICES_JSON.is_file()
    if not has_google_services:
        print("[INFO] google-services.json não encontrado; pulando plugin google-services.")
        return

    kts_path = ANDROID_DIR / "settings.gradle.kts"
    groovy_path = ANDROID_DIR / "settings.gradle"

    if kts_path.is_file():
        text = kts_path.read_text(encoding="utf-8")
        if "com.google.gms.google-services" not in text:
            text = text.replace(
                "plugins {",
                'plugins {\n    id("com.google.gms.google-services") version "4.4.2" apply false',
                1,
            )
            kts_path.write_text(text, encoding="utf-8")
            print("[OK] settings.gradle.kts atualizado com google-services.")
    elif groovy_path.is_file():
        text = groovy_path.read_text(encoding="utf-8")
        if "com.google.gms.google-services" not in text:
            text = text.replace(
                "plugins {",
                'plugins {\n    id "com.google.gms.google-services" version "4.4.2" apply false',
                1,
            )
            groovy_path.write_text(text, encoding="utf-8")
            print("[OK] settings.gradle atualizado com google-services.")


def configure_app_build_gradle():
    has_google_services = GOOGLE_SERVICES_JSON.is_file()
    has_keystore = KEY_PROPERTIES.is_file()

    kts_path = APP_DIR / "build.gradle.kts"
    groovy_path = APP_DIR / "build.gradle"

    if kts_path.is_file():
        _patch_kts_build_gradle(kts_path, has_google_services, has_keystore)
    elif groovy_path.is_file():
        _patch_groovy_build_gradle(groovy_path, has_google_services, has_keystore)
    else:
        raise FileNotFoundError("build.gradle(.kts) não encontrado em android/app/")


def _patch_kts_build_gradle(path: Path, has_google_services: bool, has_keystore: bool):
    text = path.read_text(encoding="utf-8")

    # 1. Imports para Keystore
    if has_keystore and "import java.util.Properties" not in text:
        text = (
            "import java.util.Properties\n"
            "import java.io.FileInputStream\n\n"
            + text
        )

    # 2. Plugin Google Services
    if has_google_services and "com.google.gms.google-services" not in text:
        if 'id("dev.flutter.flutter-gradle-plugin")' in text:
            text = text.replace(
                'id("dev.flutter.flutter-gradle-plugin")',
                'id("dev.flutter.flutter-gradle-plugin")\n    id("com.google.gms.google-services")',
                1,
            )
        elif "plugins {" in text:
            text = text.replace(
                "plugins {",
                'plugins {\n    id("com.google.gms.google-services")',
                1,
            )
        assert "com.google.gms.google-services" in text, "Falha ao injetar plugin google-services no build.gradle.kts"

    # 3. ApplicationId e minSdk >= 23
    text = re.sub(r'applicationId\s*=\s*"[^"]*"', f'applicationId = "{APP_ID}"', text)
    text = re.sub(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 23', text)

    # 4. Core library desugaring
    if "isCoreLibraryDesugaringEnabled" not in text:
        text = text.replace(
            "compileOptions {",
            "compileOptions {\n        isCoreLibraryDesugaringEnabled = true",
            1,
        )

    # 5. Assinatura Release (quando key.properties existe)
    if has_keystore and "keystoreProperties" not in text:
        ks_loader = """
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
"""
        text = text.replace("android {", ks_loader + "\nandroid {", 1)

        signing_block = """    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = file(keystoreProperties.getProperty("storeFile"))
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {"""
        text = text.replace("    buildTypes {", signing_block, 1)
        text = text.replace(
            'signingConfig = signingConfigs.getByName("debug")',
            'signingConfig = signingConfigs.getByName("release")',
        )

    # 6. Dependência de desugaring
    if "desugar_jdk_libs" not in text:
        text += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'

    path.write_text(text, encoding="utf-8")
    print(f"[OK] build.gradle.kts configurado (FCM={has_google_services}, Keystore={has_keystore}).")


def _patch_groovy_build_gradle(path: Path, has_google_services: bool, has_keystore: bool):
    text = path.read_text(encoding="utf-8")

    if has_google_services and "com.google.gms.google-services" not in text:
        text = text.replace(
            'id "dev.flutter.flutter-gradle-plugin"',
            'id "dev.flutter.flutter-gradle-plugin"\n    id "com.google.gms.google-services"',
            1,
        )

    text = re.sub(r'applicationId\s*=\s*"[^"]*"', f'applicationId = "{APP_ID}"', text)
    text = re.sub(r'applicationId\s+"[^"]*"', f'applicationId "{APP_ID}"', text)
    text = re.sub(r'minSdk\s*=?\s*flutter\.minSdkVersion', 'minSdk = 23', text)

    if "coreLibraryDesugaringEnabled" not in text:
        text = text.replace(
            "compileOptions {",
            "compileOptions {\n        coreLibraryDesugaringEnabled true",
            1,
        )

    if has_keystore and "keystoreProperties" not in text:
        ks_loader = """
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}
"""
        text = text.replace("android {", ks_loader + "\nandroid {", 1)
        signing_block = """    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile file(keystoreProperties['storeFile'])
            storePassword keystoreProperties['storePassword']
        }
    }

    buildTypes {"""
        text = text.replace("    buildTypes {", signing_block, 1)
        text = text.replace(
            "signingConfig = signingConfigs.debug",
            "signingConfig = signingConfigs.release",
        )
        text = text.replace(
            "signingConfig signingConfigs.debug",
            "signingConfig signingConfigs.release",
        )

    if "desugar_jdk_libs" not in text:
        text += '\ndependencies {\n    coreLibraryDesugaring "com.android.tools:desugar_jdk_libs:2.1.4"\n}\n'

    path.write_text(text, encoding="utf-8")
    print(f"[OK] build.gradle (Groovy) configurado (FCM={has_google_services}, Keystore={has_keystore}).")


if __name__ == "__main__":
    configure_manifest()
    configure_settings_gradle()
    configure_app_build_gradle()
