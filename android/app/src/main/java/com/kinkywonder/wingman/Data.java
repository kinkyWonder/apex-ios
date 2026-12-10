package com.kinkywonder.wingman;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import org.json.*;
import javax.net.ssl.HttpsURLConnection;
import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import java.util.regex.*;
import java.util.concurrent.*;

final class Data {
    static final String BASE="https://api.apexlegendsstatus.com";
    static final String ATTRIBUTION="https://apexlegendsstatus.com";
    static final String[] MODES={"ranked","pubs","wildcard"};
    static final String[] RANKS={"Rookie","Bronze","Silver","Gold","Platinum","Diamond","Master","Apex Predator"};
    static final int[] TIERS={0,1000,3000,5500,8500,12000,16000};
    static final String[] ROMAN={"","I","II","III","IV"};
    static final String[] MAPS={"worlds-edge","olympus","kings-canyon","storm-point","broken-moon","e-district"};
    static final String[] MAP_NAMES={"World's Edge","Olympus","Kings Canyon","Storm Point","Broken Moon","E-District"};
    static final String[] MAP_RU={"Край света","Олимп","Каньон Кингс","Место бури","Расколотая луна","Квартал Электро"};
    static final int LIMIT=4_000_000;
    static final String[] PUBLIC_PATHS={"battle_royale/ranked","battle_royale/pubs","wildcard/pubs"};
    static long now(){return System.currentTimeMillis()/1000;}
    static String mapKey(String name){
        String key=name.toLowerCase(Locale.ROOT).replaceAll("[’']", "").replaceAll("[^a-z0-9]+","-").replaceAll("^-|-$","");
        for(String m:MAPS)if(key.equals(m)||key.startsWith(m+"-"))return m;
        return key;
    }
    static String name(String map,boolean ru){String key=mapKey(map);for(int i=0;i<MAPS.length;i++) if(MAPS[i].equals(key)) {
        String suffix=map.toLowerCase(Locale.ROOT).contains("night") ? (ru ? " · ночь" : " · night") : "";
        return (ru?MAP_RU[i]:MAP_NAMES[i])+suffix;
    } return map;}
    static JSONObject object(JSONObject parent,String key){ JSONObject v=parent.optJSONObject(key);return v==null?new JSONObject():v;}
    static JSONArray array(JSONObject parent,String key){ JSONArray v=parent.optJSONArray(key);return v==null?new JSONArray():v;}
    static void set(JSONObject j,String key,Object value){try{j.put(key,value);}catch(JSONException ignored){}}
    static byte[] read(InputStream is,int max)throws IOException{
        ByteArrayOutputStream out=new ByteArrayOutputStream();byte[] b=new byte[8192];int n;
        while((n=is.read(b))!=-1) {if(out.size()+n>max)throw new IOException("size");out.write(b,0,n);}return out.toByteArray();
    }
    static JSONObject req(String path,String token)throws Exception{
        return new JSONObject(new String(fetch(BASE+path,token),StandardCharsets.UTF_8));
    }
    static byte[] fetch(String url,String token)throws Exception{
        HttpsURLConnection c=(HttpsURLConnection)new URL(url).openConnection();
        c.setInstanceFollowRedirects(false);c.setConnectTimeout(token==null?4500:8000);c.setReadTimeout(token==null?6500:10000);
        c.setRequestProperty("Accept","*/*");c.setRequestProperty("User-Agent","WingmanAndroid/1.0");
        if(token!=null)c.setRequestProperty("Authorization",token);
        try{
            int status=c.getResponseCode();
            if(status!=200)throw new HttpStatus(status);
            try(InputStream is=c.getInputStream()){return read(is,LIMIT);}
        }finally{c.disconnect();}
    }
    static class HttpStatus extends IOException {final int status;HttpStatus(int s){status=s;}}
    static boolean goodAsset(String value){
        try {
            URI u=URI.create(value);String host=u.getHost();
            return "https".equals(u.getScheme())&&u.getUserInfo()==null&&u.getPort()==-1&&host!=null&&(
                host.equals("apexlegendsstatus.com")||host.endsWith(".apexlegendsstatus.com")||
                host.equals("drop-assets.ea.com")||host.equals("media.contentapi.ea.com")||host.equals("cdn.ea.com"));
        } catch(IllegalArgumentException ex){return false;}
    }
    static JSONObject catalog(Context c){
        try(InputStream is=c.getAssets().open("catalog.json")){return new JSONObject(new String(read(is,100000),StandardCharsets.UTF_8));}
        catch(Exception e){return new JSONObject();}
    }
    static String rankIcon(Context c,JSONObject rank){
        String direct=rank.optString("icon");
        if(goodAsset(direct))return direct;
        JSONObject icons=object(catalog(c),"ranks");
        String slug=rank.optString("tier").toLowerCase(Locale.ROOT).replace(' ','-');
        String url=icons.optString(slug+"-"+rank.optInt("division"),icons.optString(slug));
        return goodAsset(url)?url:"";
    }
    static String mapArt(Context c,String map){
        String url=object(catalog(c),"maps").optString(mapKey(map)); return goodAsset(url)?url:"";
    }
    static Bitmap cached(Context c,String url,boolean network){
        if(!goodAsset(url))return null;
        try{
            byte[] sum=MessageDigest.getInstance("SHA-256").digest(url.getBytes(StandardCharsets.UTF_8));
            String filename=android.util.Base64.encodeToString(sum,android.util.Base64.NO_WRAP|android.util.Base64.URL_SAFE);
            File file=new File(c.getCacheDir(),filename+".image");
            if(file.exists()){Bitmap b=decode(java.nio.file.Files.readAllBytes(file.toPath()));if(b!=null)return b;}
            if(!network)return null;
            byte[] bytes=fetch(url,null);Bitmap b=decode(bytes);
            if(b!=null)try(FileOutputStream s=new FileOutputStream(file)){s.write(bytes);}
            return b;
        }catch(Exception e){return null;}
    }
    static Bitmap decode(byte[] b){
        BitmapFactory.Options o=new BitmapFactory.Options();o.inJustDecodeBounds=true;
        BitmapFactory.decodeByteArray(b,0,b.length,o);if(o.outWidth<=0||o.outHeight<=0)return null;
        o.inSampleSize=Math.max(1,Integer.highestOneBit(Math.max(o.outWidth,o.outHeight)/640));
        o.inJustDecodeBounds=false;return BitmapFactory.decodeByteArray(b,0,b.length,o);
    }
    static String rankName(JSONObject rank){
        String t=rank.optString("tier","—");int d=rank.optInt("division");
        return d>=1&&d<=4&&!"Master".equals(t)&&!"Apex Predator".equals(t)&&!"Unranked".equals(t)?t+" "+ROMAN[d]:t;
    }
    static JSONObject parseRank(JSONObject response,String platform)throws IOException{
        JSONObject raw=object(object(response,"global"),"rank");
        if(!raw.has("rankScore")&&!raw.has("rankName"))throw new IOException("rank schema");
        JSONObject rank=new JSONObject();JSONObject global=object(response,"global");
        set(rank,"rp",raw.optInt("rankScore",-1));set(rank,"player",global.optString("name"));
        String tier=raw.optString("rankName","Unranked");if(tier.equalsIgnoreCase("Predator"))tier="Apex Predator";
        for(String t:RANKS)if(tier.equalsIgnoreCase(t))tier=t;
        set(rank,"tier",tier);set(rank,"division",raw.optInt("rankDiv"));set(rank,"icon",raw.optString("rankImg"));
        String split=raw.optString("rankedSeason",raw.optString("rankSeason"));set(rank,"split",split);
        JSONObject meta=object(raw,"rankedSeasonMeta");long start=meta.optLong("start"),end=meta.optLong("end");
        if(start>0&&start<=now()&&end>now()&&end>start&&end-now()<120L*86400)set(rank,"splitEnd",end);
        int which=Arrays.asList(RANKS).indexOf(tier), rp=rank.optInt("rp",-1);
        // Season 31 thresholds, sourced in project README; do not assume future season tables.
        if(which>=0&&which<6&&rp>=TIERS[which]&&rp<TIERS[which+1]&&
           (split.isEmpty()||split.toLowerCase(Locale.ROOT).matches("season[ _-]*31(?:[^0-9].*)?"))) {
            set(rank,"goal",RANKS[which+1]);set(rank,"threshold",TIERS[which+1]);
        }
        return rank;
    }
    static JSONObject parseMaps(JSONObject raw){
        JSONObject data=raw.optJSONObject("data");if(data!=null)raw=data;
        JSONObject out=new JSONObject();
        for(String mode:MODES){
            JSONObject src=new JSONObject();
            String[] aliases=switch(mode){
                case "ranked" -> new String[]{"ranked","ranked_battle_royale","battle_royale_ranked"};
                case "pubs" -> new String[]{"battle_royale","battle_royale_pubs","pubs","unranked"};
                default -> new String[]{"wildcard","wild_card","wildcard_pubs","freestyle","freestyle_pubs","joker"};
            };
            for(String alias:aliases){JSONObject v=raw.optJSONObject(alias);if(v!=null){src=v;break;}}
            if(mode.equals("pubs")&&src.has("pubs"))src=object(src,"pubs");
            if(mode.equals("ranked")&&src.length()==0)src=object(object(raw,"battle_royale"),"ranked");
            List<JSONObject> schedule=new ArrayList<>();
            for(String k:new String[]{"current","next"})addSlot(schedule,src.optJSONObject(k));
            for(String k:new String[]{"schedule","upcoming","rotation"}){
                JSONArray items=array(src,k);for(int i=0;i<items.length();i++)addSlot(schedule,items.optJSONObject(i));
            }
            schedule.sort(Comparator.comparingLong(j->j.optLong("start")));
            JSONArray result=new JSONArray(); for(JSONObject v:schedule)result.put(v);
            set(out,mode,result);
        }
        return out;
    }
    static void addSlot(List<JSONObject> result,JSONObject row){
        if(row==null)return;
        long start=epoch(row.opt("start"),row.optLong("startTimestamp")),end=epoch(row.opt("end"),row.optLong("endTimestamp"));
        String map=row.optString("map",row.optString("name")).replaceFirst("(?i)\\s+[–-]\\s+(wildcard|freestyle)$","");
        if(start<=0||end<=start||map.trim().isEmpty()||map.equalsIgnoreCase("unknown"))return;
        for(JSONObject e:result)if(e.optLong("start")==start&&e.optString("map").equals(map))return;
        JSONObject item=new JSONObject();set(item,"map",map);set(item,"start",start);set(item,"end",end);result.add(item);
    }
    static long epoch(Object value,long fallback){
        long n;
        try{n=value==null?fallback:Long.parseLong(value.toString());}
        catch(NumberFormatException e){try{return java.time.Instant.parse(value.toString()).getEpochSecond();}catch(Exception ignored){return fallback;}}
        return n>=100_000_000_000L?n/1000L:n;
    }
    private static final Pattern PUBLIC_PART=Pattern.compile("(?is)<h[34]\\b[^>]*>(.*?)</h[34]\\s*>|<span[^>]*?\\bdata-tz\\s*=\\s*['\\x22]?(\\d{9,13})[^>]*>");
    static List<JSONObject> parsePublic(String html){
        List<JSONObject> slots=new ArrayList<>();
        Matcher matcher=PUBLIC_PART.matcher(html);String name=null;long start=0;
        while(matcher.find()&&slots.size()<400){
            if(matcher.group(1)!=null){
                name=matcher.group(1).replaceAll("<[^>]+>","").replace("&#039;","'").replace("&#39;","'").replace("&apos;","'").replace("&amp;","&").trim();
                start=0;
            }else if(name!=null&&!name.isEmpty()){
                long stamp=epoch(matcher.group(2),0);
                if(start==0)start=stamp;
                else{
                    JSONObject row=new JSONObject();set(row,"map",name);set(row,"start",start);set(row,"end",stamp);
                    addSlot(slots,row);start=0;name=null;
                }
            }
        }
        slots.sort(Comparator.comparingLong(j->j.optLong("start")));return slots;
    }
    private static Set<String> futureMaps(JSONArray schedule,long now){
        Set<String> maps=new LinkedHashSet<>();
        for(int i=0;i<schedule.length();i++){
            JSONObject row=schedule.optJSONObject(i);
            if(row!=null&&row.optLong("end")>now)maps.add(row.optString("map"));
        }
        return maps;
    }
    static void completeMaps(JSONObject api,JSONObject old,long now){
        List<CompletableFuture<List<JSONObject>>> pending=new ArrayList<>();
        for(int i=0;i<MODES.length;i++){
            String mode=MODES[i],path=PUBLIC_PATHS[i];
            JSONArray fresh=array(api,mode),prior=array(old,mode);
            if(futureMaps(prior,now).size()>=3||futureMaps(fresh,now).size()>=3)
                pending.add(CompletableFuture.completedFuture(new ArrayList<>()));
            else pending.add(CompletableFuture.supplyAsync(()->{
                try{return parsePublic(new String(fetch(ATTRIBUTION+"/current-map/"+path,null),StandardCharsets.UTF_8));}
                catch(Exception e){return new ArrayList<>();}
            }));
        }
        for(int i=0;i<MODES.length;i++){
            String mode=MODES[i];JSONArray fresh=array(api,mode),prior=array(old,mode);
            List<JSONObject> current=new ArrayList<>();
            for(JSONArray source:new JSONArray[]{fresh,prior})for(int j=0;j<source.length();j++){
                JSONObject row=source.optJSONObject(j);if(row==null||row.optLong("end")<=now)continue;
                boolean conflict=false;
                for(JSONObject accepted:current)if(overlap(accepted,row)){conflict=true;break;}
                if(!conflict)addSlot(current,row);
            }
            for(JSONObject row:pending.get(i).join())if(row.optLong("end")>now){
                boolean conflict=false;
                for(JSONObject accepted:current)if(overlap(accepted,row)){conflict=true;break;}
                if(!conflict)addSlot(current,row);
            }
            current.sort(Comparator.comparingLong(j->j.optLong("start")));
            JSONArray result=new JSONArray(); for(JSONObject item:current)result.put(item);set(api,mode,result);
        }
    }
    private static boolean overlap(JSONObject a,JSONObject b){
        return a.optLong("start")<b.optLong("end")&&b.optLong("start")<a.optLong("end");
    }
    static JSONObject active(JSONObject state,String mode,long now){
        JSONArray arr=array(object(state,"maps"),mode);
        for(int i=arr.length()-1;i>=0;i--){JSONObject j=arr.optJSONObject(i);if(j!=null&&j.optLong("start")<=now&&j.optLong("end")>now)return j;}
        return new JSONObject();
    }
    static JSONObject next(JSONObject state,String mode,long now){
        JSONArray arr=array(object(state,"maps"),mode);
        for(int i=0;i<arr.length();i++){JSONObject j=arr.optJSONObject(i);if(j!=null&&j.optLong("start")>now)return j;}
        return new JSONObject();
    }
    static synchronized JSONObject refresh(Context ctx,boolean manual){
        Store store=new Store(ctx);JSONObject state=store.data();
        String uid=store.uid(),token=store.token(),platform=store.platform();
        if(uid.isEmpty()||token.isEmpty())return state;
        long now=now();
        if(!manual&&state.optLong("checked")>now-Math.max(60,store.minutes()*60L))return state;
        if(state.optLong("retry")>now)return state;
        JSONObject result=state;
        set(result,"rankError",0);set(result,"mapError",0);
        try {
            JSONObject rank=parseRank(req("/bridge?version=5&uid="+URLEncoder.encode(uid,"UTF-8")+"&platform="+platform,token),platform);
            if("Master".equals(rank.optString("tier"))) {
                try{
                    int val=object(object(req("/predator",token),"RP"),platform).optInt("val",-1);
                    if(val>=16000){set(rank,"goal","Apex Predator");set(rank,"threshold",val);}
                }catch(Exception ignored){}
            }
            set(result,"rank",rank); appendHistory(result,rank,now);
            set(result,"rankChecked",now);
        } catch(Exception e){
            int code=e instanceof HttpStatus?((HttpStatus)e).status:-1;
            set(result,"rankError",code);if(code==429)set(result,"retry",now+60);
        }
        JSONObject fresh=new JSONObject();
        if(result.optLong("retry")<=now)try{
            fresh=parseMaps(req("/maprotation?version=2",token));set(result,"mapChecked",now);
        }catch(Exception e){
            int code=e instanceof HttpStatus?((HttpStatus)e).status:-1;
            set(result,"mapError",code);if(code==429)set(result,"retry",now+60);
        }
        completeMaps(fresh,object(result,"maps"),now);
        set(result,"maps",fresh);
        set(result,"checked",now);
        // Settings may have changed while HTTP was in flight; never persist the old account result.
        if(uid.equals(store.uid())&&platform.equals(store.platform())&&token.equals(store.token()))store.data(result);
        return store.data();
    }
    static void appendHistory(JSONObject state,JSONObject rank,long time){
        int rp=rank.optInt("rp",-1);if(rp<0)return;
        JSONArray history=array(state,"history"),out=new JSONArray();String split=rank.optString("split");
        JSONObject last=history.optJSONObject(history.length()-1);
        if(last!=null&&last.optInt("rp")==rp&&last.optString("split").equals(split))return;
        for(int i=Math.max(0,history.length()-499);i<history.length();i++)out.put(history.optJSONObject(i));
        JSONObject item=new JSONObject();set(item,"rp",rp);set(item,"at",time);set(item,"split",split);
        out.put(item);set(state,"history",out);
    }
    static List<Integer> today(JSONObject data){
        JSONArray history=array(data,"history");List<Integer> l=new ArrayList<>();
        long midnight=java.time.LocalDate.now().atStartOfDay(java.time.ZoneId.systemDefault()).toEpochSecond();
        String lastSplit="";Integer baseline=null;
        for(int i=0;i<history.length();i++){
            JSONObject row=history.optJSONObject(i);if(row==null)continue;
            String split=row.optString("split");if(!split.isEmpty()&&!lastSplit.isEmpty()&&!split.equals(lastSplit)){l.clear();baseline=null;}
            if(row.optLong("at")<midnight){baseline=row.optInt("rp");}else{
                if(l.isEmpty()&&baseline!=null)l.add(baseline);
                l.add(row.optInt("rp"));
            }
            if(!split.isEmpty())lastSplit=split;
        }
        if(l.isEmpty()&&baseline!=null)l.add(baseline);
        return l;
    }
    static String n(int v,boolean ru){return String.format(ru?Locale.forLanguageTag("ru-RU"):Locale.US,"%,d",v);}
    static String delta(int v,boolean ru){return (v>=0?"+":"−")+n(Math.abs(v),ru);}
    static String timer(long s){
        s=Math.max(0,s);return String.format(Locale.ROOT,"%02d:%02d:%02d",s/3600,(s/60)%60,s%60);
    }
}
