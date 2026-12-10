package com.kinkywonder.wingman;

import android.app.job.*;
import android.content.*;
import java.util.concurrent.TimeUnit;

public final class UpdateJob extends JobService {
    private static final int ID=138041;
    private volatile long generation;
    static void schedule(Context context){
        JobScheduler js=context.getSystemService(JobScheduler.class);
        Store s=new Store(context);
        if(s.uid().isEmpty()||s.token().isEmpty()){js.cancel(ID);return;}
        long interval=TimeUnit.MINUTES.toMillis(Math.max(15,s.minutes()));
        JobInfo job=new JobInfo.Builder(ID,new ComponentName(context,UpdateJob.class))
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).setPersisted(true).setPeriodic(interval).build();
        js.schedule(job);
    }
    @Override public boolean onStartJob(JobParameters p){
        long current=++generation;
        Thread worker=new Thread(()->{
            Data.refresh(getApplicationContext(),false);
            if(generation==current){WingmanWidget.updateAll(this);jobFinished(p,false);}
        },"wingman-background");
        worker.start();
        return true;
    }
    @Override public boolean onStopJob(JobParameters p){generation++;return true;}
}
