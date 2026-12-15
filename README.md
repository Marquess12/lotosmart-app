# LotoSmart PRO — Aplicativo Android (APK)

Repositório exclusivo do aplicativo Android oficial do **LotoSmart PRO** (`br.com.lotosmart.app`), construído em **Flutter** com WebView nativa avançada (`flutter_inappwebview`), **Notificações Push nativas (Firebase Cloud Messaging)** e compilação 100% automatizada na nuvem via **GitHub Actions** (não é necessário instalar Flutter nem Android Studio na sua máquina).

---

## 1. Subir este repositório para o GitHub

Crie um repositório vazio chamado **`lotosmart-app`** na sua conta GitHub (`Marquess12/lotosmart-app`) e execute dentro desta pasta:

```bash
git init
git add .
git commit -m "feat: estrutura inicial do APK LotoSmart PRO com FCM e GitHub Actions"
git branch -M main
git remote add origin https://github.com/Marquess12/lotosmart-app.git
git push -u origin main
```

---

## 2. Configurar o Firebase (Gratuito — Plano Spark)

1. Acesse o [Firebase Console](https://console.firebase.google.com/) e clique em **Adicionar projeto** (ex.: `LotoSmart PRO`).
2. Clique em **Adicionar app → Android**:
   - **Nome do pacote Android**: `br.com.lotosmart.app`
   - **Apelido**: `LotoSmart PRO`
   - Baixe o arquivo **`google-services.json`**.
3. Para o **Backend (`analise_lotorias`)** enviar as notificações:
   - Vá em **Configurações do Projeto (engrenagem) → Contas de serviço → Gerar nova chave privada**.
   - Salve o arquivo JSON no servidor de produção (ex.: `firebase-service-account.json`) e configure no `.env` do `analise_lotorias`:
     ```env
     FIREBASE_CREDENTIALS_PATH=/var/www/lotosmart/firebase-service-account.json
     ```
     *(ou cole o conteúdo em linha única em `FIREBASE_CREDENTIALS_JSON`).*

---

## 3. Configurar os Secrets no GitHub (`lotosmart-app`)

No GitHub, acesse **Settings → Secrets and variables → Actions → New repository secret**:

| Secret | Obrigatório? | Como obter o valor |
| :--- | :---: | :--- |
| `APP_BASE_URL` | Opcional | `https://lotosmart.online` (já é o padrão) |
| `GOOGLE_SERVICES_JSON_BASE64` | **Sim (para Push)** | No PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("google-services.json"))` |
| `KEYSTORE_BASE64` | Recomendado | Keystore em Base64 (garante que futuras versões instalem por cima sem desinstalar) |
| `KEYSTORE_PASSWORD` | Se usar Keystore | Senha da Keystore |
| `KEY_ALIAS` | Se usar Keystore | Ex.: `lotosmart` |
| `KEY_PASSWORD` | Se usar Keystore | Senha da chave |

> **Dica para gerar a Keystore (caso tenha Java/keytool):**
> ```bash
> keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias lotosmart
> ```
> E converta para Base64 no PowerShell:
> ```powershell
> [Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Set-Clipboard
> ```
> *(Se quiser gerar um primeiro APK de teste imediatamente antes de criar a Keystore, basta deixar os secrets da Keystore vazios — o workflow assinará automaticamente em modo de teste.)*

---

## 4. Como Gerar e Baixar o APK

1. Acesse a aba **Actions** no repositório `Marquess12/lotosmart-app`.
2. Clique em **Build APK LotoSmart PRO** → **Run workflow**.
3. Informe a versão desejada (ex.: `1.0.0`) e clique em **Run workflow**.
4. Aguarde ~4 minutos. Ao finalizar:
   - O arquivo **`LotoSmart-v1.0.0.apk`** estará pronto para download em **Releases** (e também em **Artifacts**).
5. Baixe no seu celular Android, instale, faça login com sua conta Admin e vá em **Administração → Ofertas & Push (APK) → Testar no Meu Celular**!
