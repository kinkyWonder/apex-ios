package com.kinkywonder.wingman;

import android.app.PendingIntent;
import android.appwidget.*;
import android.content.*;
import android.widget.RemoteViews;
import org.json.JSONObject;

public final class WingmanWidget extends AppWidgetProvider {
    @Override public void onUpdate(Context c,AppWidgetManager manager,int[] ids){
        for(int id:ids)manager.updateAppWidget(id,views(c));
        UpdateJob.schedule(c);
    }
    static void updateAll(Context c){
        AppWidgetManager manager=AppWidgetManager.getInstance(c);
        manager.updateAppWidget(new ComponentName(c,WingmanWidget.class),views(c));
    }
    private static RemoteViews views(Context c){
        Store store=new Store(c);boolean ru=store.ru();
        JSONObject state=store.data(),rank=Data.object(state,"rank"),map=Data.active(state,"ranked",Data.now());
        RemoteViews view=new RemoteViews(c.getPackageName(),R.layout.widget);
        int rp=rank.optInt("rp",-1);
        view.setTextViewText(R.id.widget_rank,rp>=0?Data.rankName(rank)+" · "+Data.n(rp,ru)+" RP":"— RP");
        view.setTextViewText(R.id.widget_info,map.has("map")?Data.name(map.optString("map"),ru):(ru?"Открыть Wingman":"Open Wingman"));
        view.setOnClickPendingIntent(R.id.widget_root,PendingIntent.getActivity(c,901,new Intent(c,MainActivity.class),PendingIntent.FLAG_IMMUTABLE|PendingIntent.FLAG_UPDATE_CURRENT));
        return view;
    }
}
