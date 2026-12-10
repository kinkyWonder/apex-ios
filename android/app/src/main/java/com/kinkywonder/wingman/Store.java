package com.kinkywonder.wingman;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import org.json.JSONObject;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

final class Store {
    private static final String ALIAS = "wingman-als-v1";
    final SharedPreferences p;
    Store(Context c){ p=c.getSharedPreferences("wingman",Context.MODE_PRIVATE); }
    boolean ru(){return p.getBoolean("ru",true);}
    boolean glass(){return p.getBoolean("glass",true);}
    int minutes(){return p.getInt("minutes",15);}
    String uid(){return p.getString("uid","");}
    String platform(){return p.getString("platform","PC");}
    long override(){return p.getLong("splitOverride",0);}
    JSONObject data(){try{return new JSONObject(p.getString("data","{}"));}catch(Exception e){return new JSONObject();}}
    void data(JSONObject v){ p.edit().putString("data",v.toString()).apply(); }
    void save(String uid,String platform,String token,boolean ru,boolean glass,int minutes,long end)throws Exception{
        SharedPreferences.Editor e=p.edit().putString("uid",uid).putString("platform",platform).putBoolean("ru",ru)
                .putBoolean("glass",glass).putInt("minutes",minutes).putLong("splitOverride",end);
        if(!uid.equals(uid())||!platform.equals(platform()))e.remove("data");
        if(token!=null){
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE,key());
            e.putString("token",b64(cipher.getIV())+"."+b64(cipher.doFinal(token.getBytes(StandardCharsets.UTF_8))));
        }
        if(!e.commit())throw new IllegalStateException("preferences");
    }
    void clear(){
        p.edit().remove("token").remove("uid").remove("data").remove("splitOverride").apply();
    }
    String token(){
        try{
            String[] v=p.getString("token","").split("\\.");
            if(v.length!=2)return "";
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE,key(),new GCMParameterSpec(128,Base64.decode(v[0],Base64.DEFAULT)));
            return new String(cipher.doFinal(Base64.decode(v[1],Base64.DEFAULT)),StandardCharsets.UTF_8);
        }catch(Exception e){return "";}
    }
    private SecretKey key() throws Exception{
        KeyStore k=KeyStore.getInstance("AndroidKeyStore");k.load(null);
        if(k.containsAlias(ALIAS))return ((KeyStore.SecretKeyEntry)k.getEntry(ALIAS,null)).getSecretKey();
        KeyGenerator g=KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES,"AndroidKeyStore");
        g.init(new KeyGenParameterSpec.Builder(ALIAS,KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return g.generateKey();
    }
    private static String b64(byte[] b){return Base64.encodeToString(b,Base64.NO_WRAP);}
}
