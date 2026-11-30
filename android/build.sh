#!/usr/bin/env bash
set -euo pipefail
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [[ -z "$SDK" ]]; then echo "Android SDK não encontrado"; exit 1; fi
BT="$SDK/build-tools/35.0.0"
JAR="$SDK/platforms/android-35/android.jar"
mkdir -p android-out "$HOME/.android"
if [[ ! -f "$HOME/.android/debug.keystore" ]]; then keytool -genkeypair -v -keystore "$HOME/.android/debug.keystore" -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname 'CN=Android Debug,O=Android,C=US'; fi
for variant in original independente; do
  work="$(mktemp -d)"
  pkg="pt.natal2026.$variant"
  label="Natal 2026"
  url="https://karlovitch.github.io/natal-2026/"
  if [[ "$variant" == independente ]]; then label="Natal 2026 — Independente"; url="${url}independente/"; fi
  mkdir -p "$work/src" "$work/classes" "$work/dex" "$work/res/drawable"
  cat > "$work/AndroidManifest.xml" <<EOF
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="$pkg" android:versionCode="1" android:versionName="1.0">
<uses-sdk android:minSdkVersion="26" android:targetSdkVersion="34"/>
<uses-permission android:name="android.permission.INTERNET"/>
<application android:label="$label" android:icon="@drawable/icon" android:theme="@android:style/Theme.Material.Light.NoActionBar" android:usesCleartextTraffic="false" android:allowBackup="false">
<activity android:name=".MainActivity" android:exported="true" android:configChanges="orientation|screenSize|keyboardHidden">
<intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent-filter>
</activity></application></manifest>
EOF
  cat > "$work/res/drawable/icon.xml" <<'EOF'
<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
<path android:fillColor="#173F32" android:pathData="M0,0 L108,0 L108,108 L0,108 Z"/>
<path android:fillColor="#C6A15B" android:pathData="M20,39 L88,39 L88,51 L20,51 Z M25,54 L83,54 L83,88 L25,88 Z"/>
<path android:fillColor="#8E2F3C" android:pathData="M48,39 L60,39 L60,88 L48,88 Z"/>
<path android:strokeColor="#C6A15B" android:strokeWidth="6" android:fillColor="#00000000" android:pathData="M54,39 Q20,38 30,22 Q40,10 54,39 Q68,10 78,22 Q88,38 54,39"/>
</vector>
EOF
  cat > "$work/src/MainActivity.java" <<'EOF'
package PACKAGE_NAME;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.print.PrintManager;
import android.webkit.*;
import android.widget.*;
import android.view.ViewGroup;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import org.json.JSONObject;

public class MainActivity extends Activity {
    private static final String HOME = "APP_URL";
    private WebView web;
    private ValueCallback<Uri[]> chooser;
    private String pendingBackup;
    private static final int PICK = 11, SAVE = 12;
    private boolean trusted(Uri uri) {
        return "https".equals(uri.getScheme()) && "karlovitch.github.io".equals(uri.getHost()) &&
               uri.getPath() != null && uri.getPath().startsWith("/natal-2026/");
    }
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().setStatusBarColor(0xff173f32);
        getWindow().setNavigationBarColor(0xff173f32);
        LinearLayout layout = new LinearLayout(this);
        layout.setOrientation(LinearLayout.VERTICAL);
        LinearLayout bar = new LinearLayout(this);
        bar.setBackgroundColor(0xff173f32);
        TextView title = new TextView(this);
        title.setText("Presentes de Natal 2026");
        title.setTextColor(0xfffff8e7);
        title.setTextSize(16);
        title.setPadding(16, 10, 4, 10);
        bar.addView(title,new LinearLayout.LayoutParams(0,-2,1));
        Button refresh = new Button(this); refresh.setText("Atualizar");
        bar.addView(refresh); refresh.setOnClickListener(v -> web.reload());
        layout.addView(bar);
        web = new WebView(this);
        layout.addView(web,new LinearLayout.LayoutParams(-1,0,1));
        setContentView(layout);
        WebSettings settings = web.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(true);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        settings.setCacheMode(WebSettings.LOAD_DEFAULT);
        web.addJavascriptInterface(new Bridge(),"NatalAndroid");
        web.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView w, WebResourceRequest r) {
                if (!r.isForMainFrame()) return true;
                Uri uri=r.getUrl();
                if (trusted(uri)) return false;
                if ("https".equals(uri.getScheme()) || "http".equals(uri.getScheme())) {
                    try { startActivity(new Intent(Intent.ACTION_VIEW, uri)); } catch(Exception ignored) {}
                }
                return true;
            }
            @Override public void onPageFinished(WebView w,String url) {
                if (trusted(Uri.parse(url))) w.evaluateJavascript("window.print=function(){NatalAndroid.printPage();};",null);
            }
            @Override public void onReceivedError(WebView w, WebResourceRequest r, WebResourceError e) {
                if(r.isForMainFrame()) Toast.makeText(MainActivity.this,"Sem ligação ou página indisponível. Tenta Atualizar.",Toast.LENGTH_LONG).show();
            }
        });
        web.setWebChromeClient(new WebChromeClient() {
            @Override public boolean onShowFileChooser(WebView w, ValueCallback<Uri[]> cb, FileChooserParams params) {
                if(chooser!=null) chooser.onReceiveValue(null);
                chooser=cb;
                try { startActivityForResult(params.createIntent(),PICK); }
                catch(Exception e) { chooser.onReceiveValue(null); chooser=null; }
                return true;
            }
        });
        web.setDownloadListener((url,ua,disposition,mime,length) -> {
            if(url.startsWith("blob:") && web.getUrl()!=null && trusted(Uri.parse(web.getUrl()))) {
                web.evaluateJavascript("fetch("+JSONObject.quote(url)+").then(r=>r.text()).then(s=>NatalAndroid.saveBackup(s)).catch(()=>alert('Não foi possível guardar a cópia.'))",null);
            } else {
                Toast.makeText(this,"Formato de descarga não suportado.",Toast.LENGTH_SHORT).show();
            }
        });
        if(state==null || web.restoreState(state)==null) web.loadUrl(HOME);
    }
    public class Bridge {
        @JavascriptInterface public void saveBackup(String json) {
            if(json==null || json.length()>20000000) return;
            try { JSONObject o = new JSONObject(json); o.getJSONArray("people"); o.getJSONArray("gifts"); }
            catch(Exception e){return;}
            runOnUiThread(() -> {
                if(web.getUrl()==null || !trusted(Uri.parse(web.getUrl()))) return;
                pendingBackup=json;
                Intent i=new Intent(Intent.ACTION_CREATE_DOCUMENT);
                i.setType("application/json"); i.addCategory(Intent.CATEGORY_OPENABLE);
                i.putExtra(Intent.EXTRA_TITLE,"presentes-natal-2026.json");
                try { startActivityForResult(i,SAVE); } catch(Exception e) { pendingBackup=null; }
            });
        }
        @JavascriptInterface public void printPage() {
            runOnUiThread(() -> {
                if(web.getUrl()==null || !trusted(Uri.parse(web.getUrl()))) return;
                PrintManager pm=(PrintManager)getSystemService(PRINT_SERVICE);
                if(pm!=null) pm.print("Natal 2026",web.createPrintDocumentAdapter("Natal 2026"),null);
            });
        }
    }
    @Override protected void onActivityResult(int request,int result,Intent data) {
        super.onActivityResult(request,result,data);
        if(request==PICK && chooser!=null) {
            chooser.onReceiveValue(WebChromeClient.FileChooserParams.parseResult(result,data)); chooser=null;
        } else if(request==SAVE) {
            if(result==RESULT_OK && data!=null && data.getData()!=null && pendingBackup!=null) {
                try(OutputStream out=getContentResolver().openOutputStream(data.getData())) {
                    if(out==null) throw new Exception("Ficheiro indisponível");
                    out.write(pendingBackup.getBytes(StandardCharsets.UTF_8));
                    Toast.makeText(this,"Cópia guardada",Toast.LENGTH_SHORT).show();
                } catch(Exception e){Toast.makeText(this,"Erro ao guardar a cópia",Toast.LENGTH_LONG).show();}
            }
            pendingBackup=null;
        }
    }
    @Override protected void onSaveInstanceState(Bundle out){super.onSaveInstanceState(out);web.saveState(out);}
    @Override public void onBackPressed(){if(web.canGoBack())web.goBack();else super.onBackPressed();}
}
EOF
  sed -i "s|PACKAGE_NAME|$pkg|g;s|APP_URL|$url|g" "$work/src/MainActivity.java"
  "$BT/aapt2" compile --dir "$work/res" -o "$work/res.zip"
  "$BT/aapt2" link -I "$JAR" --manifest "$work/AndroidManifest.xml" -o "$work/unsigned.apk" "$work/res.zip"
  javac -source 8 -target 8 -encoding UTF-8 -classpath "$JAR" -d "$work/classes" "$work/src/MainActivity.java"
  "$BT/d8" --min-api 26 --lib "$JAR" --output "$work/dex" $(find "$work/classes" -name '*.class')
  (cd "$work/dex" && zip -q "$work/unsigned.apk" classes.dex)
  "$BT/zipalign" -f -p 4 "$work/unsigned.apk" "$work/aligned.apk"
  "$BT/apksigner" sign --ks "$HOME/.android/debug.keystore" --ks-key-alias androiddebugkey --ks-pass pass:android --key-pass pass:android --out "android-out/Natal2026-$variant.apk" "$work/aligned.apk"
  "$BT/apksigner" verify --verbose "android-out/Natal2026-$variant.apk"
  rm -rf "$work"
done
