package com.nomad.cloudverify

import android.app.Activity
import android.os.Bundle
import android.widget.TextView

/**
 * Minimal verification target for the AL-5 cloud build environment.
 * Deliberately dependency-free: no AndroidX, no resources, no Compose.
 */
class MainActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val label = TextView(this)
        label.text = "Nomad AL-5 - cloud build verification"
        setContentView(label)
    }
}