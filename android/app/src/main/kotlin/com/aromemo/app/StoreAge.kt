package com.aromemo.app

import android.app.Activity
import com.google.android.gms.tasks.Tasks
import com.google.android.play.agesignals.AgeSignalsAccessRequest
import com.google.android.play.agesignals.AgeSignalsManagerFactory
import com.google.android.play.agesignals.AgeSignalsRequest
import com.google.android.play.agesignals.ApplicableAgeFeaturesRequest
import com.google.android.play.agesignals.model.AgeSignalsStatus
import com.google.android.play.agesignals.model.ApplicableAgeFeature
import io.flutter.plugin.common.MethodChannel

// Google Play가 알려 주는 나이대를 읽습니다(미국 텍사스·캘리포니아 법).
// 법에 따라 나이대를 알려야 하는 사람에게만 요청하므로, 다른 나라에서는 아무 창도 뜨지 않습니다.
// 공유하지 않았거나 확인이 끝나지 않은 사람, Play 밖에서 설치한 앱, 오류는 모두 모름(null)입니다.
object StoreAge {
    fun read(activity: Activity, result: MethodChannel.Result) {
        try {
            val manager = AgeSignalsManagerFactory.create(activity.applicationContext)
            manager.getApplicableAgeFeatures(ApplicableAgeFeaturesRequest.builder().build())
                .onSuccessTask { applicable ->
                    if (ApplicableAgeFeature.MANDATORY_SHARING in applicable.features()) {
                        manager.requestAgeSignalsAccess(
                            AgeSignalsAccessRequest.builder().setActivity(activity).build()
                        )
                    } else {
                        Tasks.forCanceled()
                    }
                }
                .onSuccessTask { access ->
                    if (access.ageSignalsStatus() == AgeSignalsStatus.SHARED) {
                        manager.checkAgeSignals(AgeSignalsRequest.builder().build())
                    } else {
                        Tasks.forCanceled()
                    }
                }
                .addOnCompleteListener { task ->
                    val age = if (task.isSuccessful) task.result else null
                    result.success(age?.let { mapOf("lower" to it.ageLower(), "upper" to it.ageUpper()) })
                }
        } catch (_: Exception) {
            result.success(null)
        }
    }
}
