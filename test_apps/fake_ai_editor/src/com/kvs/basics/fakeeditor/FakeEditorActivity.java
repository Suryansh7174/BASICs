package com.kvs.basics.fakeeditor;

import android.app.Activity;
import android.os.Build;
import android.os.Bundle;
import android.text.InputType;
import android.view.WindowInsets;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

/**
 * Isolated offline test app with bottom-docked chat controls simulating a real
 * AI chat layout so BASICs AccessibilityService extraction, top-docked overlay,
 * password exclusion, and Send non-interference can be verified without overlap.
 */
public class FakeEditorActivity extends Activity {
    private EditText composerInput;
    private EditText passwordInput;
    private TextView chatTranscript;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int pad = dp(16);
        root.setPadding(pad, dp(40), pad, dp(16));

        TextView header = new TextView(this);
        header.setText("Fake AI Editor (Offline Test Target)");
        header.setTextSize(18f);
        root.addView(header);

        chatTranscript = new TextView(this);
        chatTranscript.setText("Status: ready (no network)");
        chatTranscript.setPadding(0, dp(16), 0, dp(16));
        root.addView(
            chatTranscript,
            new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        );

        passwordInput = new EditText(this);
        passwordInput.setHint("Password test field");
        passwordInput.setContentDescription("Password test field");
        passwordInput.setInputType(
            InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD
        );
        root.addView(passwordInput);

        composerInput = new EditText(this);
        composerInput.setHint("Type a prompt...");
        composerInput.setContentDescription("Prompt composer");
        composerInput.setInputType(
            InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE
        );
        root.addView(composerInput);

        LinearLayout btnRow = new LinearLayout(this);
        btnRow.setOrientation(LinearLayout.HORIZONTAL);

        Button sendBtn = new Button(this);
        sendBtn.setText("Send");
        sendBtn.setContentDescription("Send prompt");
        sendBtn.setOnClickListener(v -> {
            String draft = composerInput.getText().toString();
            chatTranscript.setText("Mock sent: " + draft);
        });
        btnRow.addView(
            sendBtn,
            new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        );

        Button clearBtn = new Button(this);
        clearBtn.setText("Clear");
        clearBtn.setOnClickListener(v -> {
            composerInput.setText("");
            passwordInput.setText("");
            chatTranscript.setText("Status: ready (cleared)");
        });
        btnRow.addView(
            clearBtn,
            new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        );

        root.addView(btnRow);
        if (Build.VERSION.SDK_INT >= 30) {
            root.setOnApplyWindowInsetsListener((v, insets) -> {
                var barInsets = insets.getInsets(
                    WindowInsets.Type.systemBars() | WindowInsets.Type.ime()
                );
                v.setPadding(
                    pad + barInsets.left,
                    dp(20) + barInsets.top,
                    pad + barInsets.right,
                    dp(12) + barInsets.bottom
                );
                return insets;
            });
        }
        setContentView(root);
    }

    private int dp(int v) {
        return Math.round(v * getResources().getDisplayMetrics().density);
    }
}
