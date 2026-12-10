package com.kinkywonder.wingman;

import android.app.*;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.*;
import android.net.Uri;
import android.os.*;
import android.text.InputType;
import android.view.*;
import android.widget.*;
import org.json.*;
import java.util.*;
import java.time.*;
import java.time.format.DateTimeFormatter;
import java.util.concurrent.*;

public final class MainActivity extends Activity {
    private static final int INK=0xfff4f8fc, MUTED=0xffb0becf, CYAN=0xff8adeff, GREEN=0xff55e49a,
        PURPLE=0xffdf82ff, RED=0xffff615c;
    private final Handler clock=new Handler(Looper.getMainLooper());
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    private final ExecutorService images=Executors.newFixedThreadPool(3);
    private final android.util.LruCache<String,Bitmap> bitmaps=new android.util.LruCache<>(12);
    private Store store; private JSONObject state=new JSONObject(); private boolean busy,resumed,dialogOpen;
    private int mode=0;private long mapBoundary, manualAt;
    private FrameLayout stage;private ScrollView scroller;
    private TextView countdown, mapDetail;
    private LineBar rotationBar;
    private final Runnable tick=new Runnable(){@Override public void run(){
        if(!resumed)return;
        long now=Data.now();
        if(mapBoundary>0&&mapBoundary<=now){render();fetch(false);}
        updateTimer();
        if(!busy&&!store.uid().isEmpty()&&state.optLong("checked")<=now-store.minutes()*60L&&now-manualAt>=12)fetch(false);
        clock.postDelayed(this,1000);
    }};
    @Override public void onCreate(Bundle b){
        super.onCreate(b);
        store=new Store(this);state=store.data();
        getWindow().setStatusBarColor(Color.TRANSPARENT);getWindow().setNavigationBarColor(Color.TRANSPARENT);
        stage=new FrameLayout(this);
        stage.setOnApplyWindowInsetsListener((v,insets)->{
            if(android.os.Build.VERSION.SDK_INT>=30){
                android.graphics.Insets in=insets.getInsets(WindowInsets.Type.systemBars()|WindowInsets.Type.displayCutout());
                v.setPadding(in.left,in.top,in.right,in.bottom);
            }else v.setPadding(insets.getSystemWindowInsetLeft(),insets.getSystemWindowInsetTop(),insets.getSystemWindowInsetRight(),insets.getSystemWindowInsetBottom());
            return insets;
        });
        setContentView(stage);render();stage.requestApplyInsets();
    }
    @Override protected void onResume(){
        super.onResume();resumed=true;
        state=store.data();render();clock.removeCallbacks(tick);clock.post(tick);
    }
    @Override protected void onPause(){resumed=false;clock.removeCallbacks(tick);super.onPause();}
    @Override protected void onDestroy(){worker.shutdownNow();images.shutdownNow();super.onDestroy();}
    String words(String ru,String en){return store.ru()?ru:en;}
    int dp(float v){return Math.round(v*getResources().getDisplayMetrics().density);}
    TextView text(String content,float size,int color,String font,int style){
        TextView t=new TextView(this);t.setText(content);t.setTextSize(size);t.setTextColor(color);
        t.setFontFeatureSettings("tnum");t.setTypeface(Typeface.create(font,style));t.setIncludeFontPadding(true);
        return t;
    }
    TextView label(String content){TextView t=text(content,10,MUTED,"sans-serif-medium",Typeface.NORMAL);t.setLetterSpacing(.15f);return t;}
    TextView big(String content,float size,int color){return text(content,size,color,"sans-serif-condensed",Typeface.BOLD);}
    GradientDrawable gradient(int start,int end,float radius,int border){
        GradientDrawable d=new GradientDrawable(GradientDrawable.Orientation.TL_BR,new int[]{start,end});d.setCornerRadius(dp(radius));
        if(border!=0)d.setStroke(dp(1),border);return d;
    }
    LinearLayout stack(){LinearLayout l=new LinearLayout(this);l.setOrientation(LinearLayout.VERTICAL);return l;}
    LinearLayout row(){LinearLayout l=new LinearLayout(this);l.setOrientation(LinearLayout.HORIZONTAL);l.setGravity(Gravity.CENTER_VERTICAL);return l;}
    void gap(LinearLayout c,int h){View s=new View(this);c.addView(s,new LinearLayout.LayoutParams(1,dp(h)));}
    void add(LinearLayout c,View view){c.addView(view,new LinearLayout.LayoutParams(-1,-2));}
    FrameLayout card(LinearLayout parent){
        FrameLayout root=new FrameLayout(this);
        root.setBackground(store.glass()?gradient(0xb529455a,0xca151e32,27,0x6994adc6):gradient(0xff303135,0xff141517,27,0xff444549));
        root.setClipToOutline(true);
        if(store.glass()){
            View outline=new View(this);outline.setBackground(gradient(Color.TRANSPARENT,Color.TRANSPARENT,21,0x405e809a));
            FrameLayout.LayoutParams f=new FrameLayout.LayoutParams(-1,-1);f.setMargins(dp(5),dp(5),dp(5),dp(5));root.addView(outline,f);
        }
        LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(-1,-2);lp.bottomMargin=dp(13);
        parent.addView(root,lp);return root;
    }
    LinearLayout cardInner(FrameLayout root){
        LinearLayout body=stack();body.setPadding(dp(20),dp(19),dp(20),dp(19));
        root.addView(body,new FrameLayout.LayoutParams(-1,-2));return body;
    }
    TextView pill(String name,int color,Runnable click){
        TextView b=text(name,12,color,"sans-serif-medium",Typeface.NORMAL);b.setGravity(Gravity.CENTER);
        b.setMinHeight(dp(44));b.setPadding(dp(12),0,dp(12),0);
        b.setBackground(gradient(0xb7212d3a,0xbf14212f,19,0x577e9bae));
        if(click!=null){b.setOnClickListener(v->click.run());b.setFocusable(true);}
        return b;
    }
    void render(){
        if(stage==null||isFinishing())return;
        int previous=scroller==null?0:scroller.getScrollY();
        stage.removeAllViews();
        stage.addView(new Backdrop(),new FrameLayout.LayoutParams(-1,-1));
        scroller=new ScrollView(this);scroller.setVerticalScrollBarEnabled(false);scroller.setFillViewport(true);
        stage.addView(scroller,new FrameLayout.LayoutParams(-1,-1));
        LinearLayout base=stack();base.setPadding(dp(16),dp(16),dp(16),dp(24));
        scroller.addView(base,new ScrollView.LayoutParams(-1,-2));
        LinearLayout top=row();LinearLayout brand=stack();
        brand.addView(label("APEX LEGENDS"));
        TextView title=big("Wingman",36,INK);title.setLetterSpacing(-.04f);brand.addView(title);
        top.addView(brand,new LinearLayout.LayoutParams(0,-2,1));
        top.addView(pill(words("Обновить","Refresh"),CYAN,()->fetch(true)));
        TextView gear=pill("⚙",INK,this::settings);gear.setContentDescription(words("Настройки","Settings"));
        LinearLayout.LayoutParams gl=new LinearLayout.LayoutParams(-2,-2);gl.leftMargin=dp(7);top.addView(gear,gl);
        add(base,top);gap(base,17);
        if(store.uid().isEmpty()||store.token().isEmpty()){
            LinearLayout body=cardInner(card(base));
            add(body,big(words("Подключи профиль","Connect your profile"),23,INK));
            add(body,text(words("Добавь Apex UID и ключ Apex Legends Status в настройках.","Enter your Apex UID and Apex Legends Status key in settings."),14,MUTED,"sans-serif",0));
            gap(body,7);body.addView(pill(words("Открыть настройки","Open settings"),CYAN,this::settings));
        }else if(busy||state.optInt("rankError")!=0||state.optInt("mapError")!=0){
            String msg=busy?words("Обновляю данные…","Refreshing…"):message();
            add(base,text(msg,12,busy?MUTED:0xffff9f8c,"sans-serif-medium",0));gap(base,8);
        }
        JSONObject rank=Data.object(state,"rank"); renderRank(base,rank);
        renderHistory(base);
        renderMaps(base);
        TextView attribution=text("Data provided by Apex Legends Status",12,CYAN,"sans-serif-medium",0);
        attribution.setPaintFlags(attribution.getPaintFlags()|Paint.UNDERLINE_TEXT_FLAG);
        attribution.setPadding(dp(3),dp(12),0,dp(10));attribution.setOnClickListener(v->open(Data.ATTRIBUTION));add(base,attribution);
        if(previous>0)scroller.post(()->{if(scroller!=null)scroller.scrollTo(0,previous);});
        updateTimer();
    }
    String message(){
        int status=state.optInt("rankError",state.optInt("mapError"));
        if(status==0)status=state.optInt("mapError");
        return switch(status){
            case 401,403->words("ALS не принял ключ. Проверь настройки.","ALS rejected the key. Check your settings.");
            case 404->words("Профиль не найден. Проверь UID и платформу.","Profile not found. Check the UID and platform.");
            case 429->words("Лимит ALS. Повторю позже.","ALS rate limit. Retrying later.");
            default->words("Не удалось обновить. Показаны сохранённые данные.","Update failed. Showing saved data.");
        };
    }
    void renderRank(LinearLayout base,JSONObject rank){
        LinearLayout body=cardInner(card(base));
        LinearLayout columns=row();columns.setGravity(Gravity.TOP);
        LinearLayout current=stack(),goal=stack();
        columns.addView(current,new LinearLayout.LayoutParams(0,-2,1));
        View stroke=new View(this);stroke.setBackgroundColor(0x516a8194);
        LinearLayout.LayoutParams st=new LinearLayout.LayoutParams(dp(1),-1);st.setMargins(dp(10),0,dp(10),0);columns.addView(stroke,st);
        columns.addView(goal,new LinearLayout.LayoutParams(0,-2,1));add(body,columns);
        add(current,label(words("ТЕКУЩИЙ РАНГ","CURRENT RANK")));
        LinearLayout nameRow=row();
        ImageView emblem=new ImageView(this);emblem.setContentDescription(null);emblem.setScaleType(ImageView.ScaleType.FIT_CENTER);
        nameRow.addView(emblem,new LinearLayout.LayoutParams(dp(38),dp(42)));
        awaitingImage(emblem,Data.rankIcon(this,rank));
        TextView name=big(Data.rankName(rank),23,store.glass()?CYAN:INK);name.setSingleLine(true);name.setEllipsize(android.text.TextUtils.TruncateAt.END);
        name.setAutoSizeTextTypeUniformWithConfiguration(11,23,1,android.util.TypedValue.COMPLEX_UNIT_SP);
        nameRow.addView(name,new LinearLayout.LayoutParams(0,dp(42),1));add(current,nameRow);
        int rp=rank.optInt("rp",-1);
        add(current,big(rp<0?"— RP":Data.n(rp,store.ru())+" RP",28,INK));
        add(goal,label(words("ЦЕЛЬ РАНГА","RANK GOAL")));
        LinearLayout nextRank=row();
        ImageView goalIcon=new ImageView(this);goalIcon.setScaleType(ImageView.ScaleType.FIT_CENTER);
        nextRank.addView(goalIcon,new LinearLayout.LayoutParams(dp(36),dp(42)));
        JSONObject target=new JSONObject();Data.set(target,"tier",rank.optString("goal",""));
        awaitingImage(goalIcon,Data.rankIcon(this,target));
        TextView goalName=big(rank.optString("goal","—"),23,PURPLE);
        goalName.setSingleLine(true);goalName.setAutoSizeTextTypeUniformWithConfiguration(11,23,1,android.util.TypedValue.COMPLEX_UNIT_SP);
        nextRank.addView(goalName,new LinearLayout.LayoutParams(0,dp(42),1));add(goal,nextRank);
        int threshold=rank.optInt("threshold",-1);
        add(goal,big(threshold>0&&rp>=0?Data.n(Math.max(0,threshold-rp),store.ru())+" RP":"— RP",28,INK));
        gap(body,14);
        if(threshold>0&&rp>=0){
            add(body,text(Data.n(rp,store.ru())+" / "+Data.n(threshold,store.ru())+" RP",12,MUTED,"monospace",0));
            LineBar bar=new LineBar(PURPLE,0xff794ff8,store.glass());bar.fraction=Math.min(1f,(float)rp/(float)threshold);
            body.addView(bar,new LinearLayout.LayoutParams(-1,dp(14)));gap(body,6);
        }
        long now=Data.now();long manual=store.override(),end=manual>now?manual:rank.optLong("splitEnd");
        String desc=words("Дата конца сплита неизвестна","Split end unavailable");
        if(end>now){
            long days=Math.max(1,(end-now+86399)/86400);
            String date=Instant.ofEpochSecond(end).atZone(ZoneId.systemDefault()).format(DateTimeFormatter.ofPattern("dd.MM · HH:mm"));
            desc=words("До "+date,"Ends "+date);
            if(threshold>0&&rp>=0)desc+=" · ~"+(Math.max(0,threshold-rp)+days-1)/days+words(" RP/день"," RP/day");
            if(manual>now)desc+=words(" · вручную"," · manual");
        }
        add(body,text(desc,12,MUTED,"sans-serif",0));
    }
    void renderHistory(LinearLayout base){
        LinearLayout body=cardInner(card(base));
        List<Integer> data=Data.today(state);int net=0,best=0,count=0;
        for(int i=1;i<data.size();i++){int diff=data.get(i)-data.get(i-1);if(diff!=0)count++;best=Math.max(best,diff);net+=diff;}
        String head=words("СЕГОДНЯ · ","TODAY · ")+(data.isEmpty()?words("НЕТ ДАННЫХ","NO DATA"):count+words(" ИЗМ. RP"," RP CHANGES"));
        add(body,label(head));gap(body,4);
        add(body,big(data.isEmpty()?"— RP":Data.delta(net,store.ru())+" RP",56,net<0?RED:GREEN));
        add(body,text(best>0?words("Лучший прирост ","Best gain ")+Data.delta(best,store.ru())+ " RP":
            (data.size()<2?words("График появится после изменений RP","Chart starts after the first RP change"):words("Пока без прироста","No gains yet")),13,MUTED,"sans-serif",0));
        gap(body,6);body.addView(new Chart(data),new LinearLayout.LayoutParams(-1,dp(110)));
    }
    void renderMaps(LinearLayout base){
        final String key=Data.MODES[mode];
        JSONObject current=Data.active(state,key,Data.now());
        FrameLayout root=card(base);
        ImageView mapPhoto=new ImageView(this);mapPhoto.setScaleType(ImageView.ScaleType.CENTER_CROP);
        root.addView(mapPhoto,new FrameLayout.LayoutParams(-1,-1));
        awaitingImage(mapPhoto,Data.mapArt(this,current.optString("map")));
        View layer=new View(this);layer.setBackground(new GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM,
            new int[]{0x7f101822,0x17203448,0xb9081019,0xf50b1118}));
        root.addView(layer,new FrameLayout.LayoutParams(-1,-1));
        LinearLayout body=cardInner(root);
        LinearLayout tabs=row();
        String[] labels={words("Рейтинг","Ranked"),words("Пабы","Pubs"),words("Джокер","Wildcard")};
        for(int i=0;i<3;i++){
            int next=i;TextView b=pill(labels[i],i==mode?CYAN:INK,()->{mode=next;render();});
            b.setSelected(i==mode);LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(0,-2,1);if(i>0)lp.leftMargin=dp(4);tabs.addView(b,lp);
        }
        add(body,tabs);gap(body,62);
        add(body,label(current.has("map")?words("●  В РОТАЦИИ","●  IN ROTATION"):words("РОТАЦИЯ КАРТ","MAP ROTATION")));
        String name=current.has("map")?Data.name(current.optString("map"),store.ru()):words("Нет активной карты","No active map");
        add(body,big(name,32,INK));
        countdown=text("—:—:—",25,INK,"monospace",Typeface.BOLD);add(body,countdown);
        mapDetail=text("",12,MUTED,"sans-serif",0);add(body,mapDetail);
        rotationBar=new LineBar(RED,0xfff03255,store.glass());body.addView(rotationBar,new LinearLayout.LayoutParams(-1,dp(14)));
        JSONArray matches=Data.array(Data.object(state,"maps"),key);
        LinkedHashSet<String> pool=new LinkedHashSet<>();
        long now=Data.now();
        for(int i=0;i<matches.length();i++){
            JSONObject item=matches.optJSONObject(i);
            if(item!=null&&item.optLong("end")>now)pool.add(Data.name(item.optString("map"),store.ru()));
        }
        if(!pool.isEmpty())add(body,text(words("Карты: ","Maps: ")+String.join(" · ",pool),11,MUTED,"sans-serif",0));
        mapBoundary=current.optLong("end",Data.next(state,key,now).optLong("start"));
    }
    void updateTimer(){
        if(countdown==null||rotationBar==null)return;
        long now=Data.now();String k=Data.MODES[mode];
        JSONObject slot=Data.active(state,k,now),next=Data.next(state,k,now);
        long end=slot.optLong("end"),start=slot.optLong("start");
        countdown.setText(end==0?"—:—:—":Data.timer(end-now));
        String info=end==0?"":words("До ","Until ")+Instant.ofEpochSecond(end).atZone(ZoneId.systemDefault()).format(DateTimeFormatter.ofPattern("HH:mm"));
        if(next.has("map"))info+=(info.isEmpty()?"":" · ")+words("Дальше: ","Next: ")+Data.name(next.optString("map"),store.ru());
        mapDetail.setText(info);
        rotationBar.fraction=end>start?(float)(now-start)/(float)(end-start):0;rotationBar.invalidate();
    }
    void fetch(boolean manual){
        if(busy||store.uid().isEmpty()||store.token().isEmpty())return;
        if(manual&&Data.now()-manualAt<10)return;
        busy=true;manualAt=Data.now();render();
        worker.execute(()->{
            JSONObject fresh=Data.refresh(getApplicationContext(),manual);
            runOnUiThread(()->{
                busy=false;if(isDestroyed())return;state=fresh;
                WingmanWidget.updateAll(this);render();
            });
        });
    }
    void awaitingImage(ImageView target,String url){
        if(url.isEmpty())return;
        Bitmap inMemory=bitmaps.get(url);if(inMemory!=null){target.setImageBitmap(inMemory);return;}
        images.execute(()->{
            Bitmap bitmap=Data.cached(this,url,true);
            if(bitmap!=null){bitmaps.put(url,bitmap);runOnUiThread(()->target.setImageBitmap(bitmap));}
        });
    }
    void open(String url){
        try{ startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse(url))); }catch(ActivityNotFoundException ignored){}
    }
    EditText field(LinearLayout body,String title,String value,int type){
        add(body,text(title,12,MUTED,"sans-serif-medium",0));
        EditText ed=new EditText(this);ed.setSingleLine(true);ed.setInputType(type);ed.setText(value);
        ed.setTextColor(INK);ed.setHintTextColor(MUTED);ed.setTextSize(15);add(body,ed);gap(body,6);return ed;
    }
    Spinner choices(LinearLayout body,String title,String[] names,int selection){
        add(body,text(title,12,MUTED,"sans-serif-medium",0));Spinner sp=new Spinner(this);
        ArrayAdapter<String> adapter=new ArrayAdapter<>(this,android.R.layout.simple_spinner_item,names);
        adapter.setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item);sp.setAdapter(adapter);
        sp.setSelection(Math.max(0,selection));sp.setMinimumHeight(dp(44));add(body,sp);gap(body,6);return sp;
    }
    void settings(){
        if(dialogOpen)return;dialogOpen=true;
        ScrollView scroll=new ScrollView(this);LinearLayout body=stack();
        body.setPadding(dp(20),dp(10),dp(20),dp(12));scroll.addView(body);
        EditText uid=field(body,"Apex UID",store.uid(),InputType.TYPE_CLASS_NUMBER);
        EditText token=field(body,words("Ключ Apex Legends Status","Apex Legends Status key"),"",
                InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_VARIATION_PASSWORD|InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        token.setHint(store.token().isEmpty()?words("Вставь ключ ALS","Paste your ALS key"):words("Пусто = не менять ключ","Leave blank to keep saved key"));
        String[] platforms={"PC","PS4","X1","SWITCH"};
        Spinner platform=choices(body,words("Платформа","Platform"),platforms,Arrays.asList(platforms).indexOf(store.platform()));
        Spinner language=choices(body,words("Язык","Language"),new String[]{"Русский","English"},store.ru()?0:1);
        Spinner theme=choices(body,words("Оформление","Design"),new String[]{words("Стекло","Glass"),words("Классика","Classic")},store.glass()?0:1);
        int[] values={1,5,15,30,60};
        List<Integer> mins=Arrays.asList(1,5,15,30,60);
        Spinner interval=choices(body,words("Обновление в приложении","Refresh in app"),
            new String[]{words("1 минута","1 minute"),words("5 минут","5 minutes"),words("15 минут","15 minutes"),words("30 минут","30 minutes"),words("1 час","1 hour")},
            mins.indexOf(store.minutes()));
        DateTimeFormatter format=DateTimeFormatter.ofPattern("uuuu-MM-dd HH:mm").withResolverStyle(java.time.format.ResolverStyle.STRICT);
        long old=store.override();
        EditText split=field(body,words("Конец сплита вручную (необязательно)","Manual split end (optional)"),
                old>0?Instant.ofEpochSecond(old).atZone(ZoneId.systemDefault()).format(format):"",
                InputType.TYPE_CLASS_DATETIME|InputType.TYPE_DATETIME_VARIATION_NORMAL);
        split.setInputType(InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);split.setHint("2027-01-01 20:00");
        add(body,text(words("Фоновый виджет: минимум 15 минут; точное время зависит от Android.","Background widget: at least 15 minutes; timing depends on Android."),12,MUTED,"sans-serif",0));
        if(!store.uid().isEmpty()){
            gap(body,6);
            add(body,pill(words("Отключить профиль","Disconnect profile"),RED,()->new AlertDialog.Builder(this)
                .setMessage(words("Удалить сохранённые UID, ключ и историю RP?","Delete the saved UID, key, and RP history?"))
                .setNegativeButton(words("Отмена","Cancel"),null).setPositiveButton(words("Удалить","Delete"),(d,w)->{
                    store.clear();UpdateJob.schedule(this);WingmanWidget.updateAll(this);state=store.data();render();
                    if(activeSettings!=null)activeSettings.dismiss();
                }).show()));
        }
        AlertDialog dialog=new AlertDialog.Builder(this)
                .setTitle(words("Настройки Wingman","Wingman settings")).setView(scroll)
                .setNegativeButton(words("Отмена","Cancel"),null).setPositiveButton(words("Сохранить","Save"),null).create();
        activeSettings=dialog;dialog.setOnDismissListener(d->{dialogOpen=false;activeSettings=null;});
        dialog.setOnShowListener(ignored->dialog.getButton(DialogInterface.BUTTON_POSITIVE).setOnClickListener(v->{
            String id=uid.getText().toString().trim();String key=token.getText().toString().trim();
            if(!id.isEmpty()&&!id.matches("[0-9]{1,32}")){uid.setError(words("Только цифры","Digits only"));return;}
            if((!id.isEmpty()&&key.isEmpty()&&store.token().isEmpty())||(!key.isEmpty()&&!key.matches("[!-~]{1,256}"))){
                token.setError(words("Вставь ключ без пробелов","Enter a key without spaces"));return;
            }
            if(id.isEmpty()&&!key.isEmpty()){uid.setError(words("Укажи UID","Enter a UID"));return;}
            long end=0;
            if(split.length()>0)try{
                end=LocalDateTime.parse(split.getText().toString().trim(),format).atZone(ZoneId.systemDefault()).toEpochSecond();
                if(end<=Data.now())throw new IllegalArgumentException("date");
            }catch(Exception e){split.setError(words("Будущая дата в формате ГГГГ-ММ-ДД ЧЧ:ММ","Future date as YYYY-MM-DD HH:MM"));return;}
            try{
                store.save(id,platforms[platform.getSelectedItemPosition()],key.isEmpty()?null:key,language.getSelectedItemPosition()==0,
                        theme.getSelectedItemPosition()==0,values[interval.getSelectedItemPosition()],end);
                dialog.dismiss();state=store.data();render();WingmanWidget.updateAll(this);UpdateJob.schedule(this);
                manualAt=0;fetch(true);
            }catch(Exception e){Toast.makeText(this,words("Не удалось сохранить настройки","Couldn't save settings"),Toast.LENGTH_SHORT).show();}
        }));
        dialog.show();
    }
    private AlertDialog activeSettings;
    private final class Backdrop extends View {
        final Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);
        Backdrop(){super(MainActivity.this);}
        @Override protected void onDraw(Canvas c){
            float w=getWidth(),h=getHeight();
            if(!store.glass()){p.setShader(new LinearGradient(0,0,w,h,new int[]{0xff11111b,0xff121927,0xff05121d},null,Shader.TileMode.CLAMP));c.drawPaint(p);return;}
            p.setShader(new LinearGradient(0,0,w,h,new int[]{0xff091620,0xff172c42,0xff0a131e},null,Shader.TileMode.CLAMP));c.drawPaint(p);
            p.setShader(new RadialGradient(w*.9f,h*.18f,w*.72f,new int[]{0x858d2736,0x008d2736},null,Shader.TileMode.CLAMP));c.drawPaint(p);
            p.setShader(new RadialGradient(w*.06f,h*.67f,w*.74f,new int[]{0x7654202f,0x0054202f},null,Shader.TileMode.CLAMP));c.drawPaint(p);
            p.setShader(null);p.setColor(0x41384e61);p.setStrokeWidth(dp(1));
            c.drawLine(-w*.1f,h*.64f,w*.78f,h*.28f,p);c.drawLine(w*.25f,h,w*1.1f,h*.54f,p);
            Path slant=new Path();slant.moveTo(w*.81f,0);slant.lineTo(w*.98f,0);slant.lineTo(w*.48f,h*.61f);slant.lineTo(w*.33f,h*.61f);slant.close();
            p.setColor(0x2ccc3c4b);c.drawPath(slant,p);
        }
    }
    private final class LineBar extends View {
        final Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);
        final int primary,secondary;final boolean segments;float fraction;
        LineBar(int primary,int secondary,boolean segments){super(MainActivity.this);this.primary=primary;this.secondary=secondary;this.segments=segments;}
        @Override protected void onDraw(Canvas c){
            float w=getWidth(),cy=getHeight()/2f,x=w*Math.max(0,Math.min(1,fraction));
            p.setShader(null);p.setColor(0x61718091);float radius=dp(3.5f);
            c.drawRoundRect(0,cy-radius,w,cy+radius,radius,radius,p);
            if(x<=0)return;
            p.setShader(new LinearGradient(0,0,w,0,secondary,primary,Shader.TileMode.CLAMP));
            c.drawRoundRect(0,cy-radius,x,cy+radius,radius,radius,p);p.setShader(null);
            if(segments){
                p.setColor(0x80f6caff);p.setStrokeWidth(dp(1));
                for(int i=1;i<5;i++){float g=w*i/5f;if(g<x)c.drawLine(g,cy-radius,g,cy+radius,p);}
            }
        }
    }
    private final class Chart extends View{
        final Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);final List<Integer> points;
        Chart(List<Integer> data){super(MainActivity.this);points=data;}
        @Override protected void onDraw(Canvas c){
            float w=getWidth(),h=getHeight(),x0=dp(5),x1=w-dp(6),y0=dp(9),y1=h-dp(9);
            if(w<=2*x0||h<=2*y0)return;
            p.setShader(null);p.setColor(0x48758d9f);p.setStrokeWidth(dp(1));
            for(int i=0;i<7;i++){float x=x0+(x1-x0)*i/6;c.drawLine(x,y0,x,y1,p);}
            c.drawLine(x0,y1,x1,y1,p);if(points.isEmpty())return;
            int lo=Collections.min(points),hi=Collections.max(points);
            Path line=new Path(),fill=new Path();float lastX=x0,lastY=y1;
            for(int i=0;i<points.size();i++){
                float x=x0+(x1-x0)*i/Math.max(1,points.size()-1),y=lo==hi?(y0+y1)/2:y1-(y1-y0)*(points.get(i)-lo)/(float)(hi-lo);
                if(i==0){line.moveTo(x,y);fill.moveTo(x,y);}else{line.lineTo(x,y);fill.lineTo(x,y);}
                lastX=x;lastY=y;
            }
            fill.lineTo(lastX,y1);fill.lineTo(x0,y1);fill.close();
            p.setShader(new LinearGradient(0,y0,0,y1,0x5d75dac9,0x006ecfda,Shader.TileMode.CLAMP));c.drawPath(fill,p);
            p.setStyle(Paint.Style.STROKE);p.setStrokeCap(Paint.Cap.ROUND);p.setStrokeJoin(Paint.Join.ROUND);p.setStrokeWidth(dp(3));
            if(store.glass())p.setShader(new LinearGradient(x0,0,x1,0,new int[]{0xff53caff,GREEN,0xffdec185,RED},new float[]{0,.39f,.66f,1},Shader.TileMode.CLAMP));else {p.setShader(null);p.setColor(RED);}
            c.drawPath(line,p);p.setStyle(Paint.Style.FILL);p.setShader(null);p.setColor(RED);c.drawCircle(lastX,lastY,dp(5),p);
        }
    }
}
