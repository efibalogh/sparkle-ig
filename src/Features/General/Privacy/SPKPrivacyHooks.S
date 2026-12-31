.macro SAVE_ARGS
    stp x0, x1, [sp, #-0x50]!
    stp x2, x3, [sp, #0x10]
    stp x4, x5, [sp, #0x20]
    stp x6, x7, [sp, #0x30]
    stp x8, x30, [sp, #0x40]
.endm
.macro RESTORE_ARGS
    ldp x0, x1, [sp]
    ldp x2, x3, [sp, #0x10]
    ldp x4, x5, [sp, #0x20]
    ldp x6, x7, [sp, #0x30]
    ldp x8, x30, [sp, #0x40]
    add sp, sp, #0x50
.endm
.macro VOID_HOOK name, orig, cat
    .p2align 2
    .globl _\name
_\name:
    SAVE_ARGS
    mov w0, #\cat
    bl _spk_privacy_telemetry_blocked
    cbz w0, 1f
    ldp x8, x30, [sp, #0x40]
    add sp, sp, #0x50
    ret
1:
    RESTORE_ARGS
    adrp x16, _\orig@PAGE
    ldr x16, [x16, _\orig@PAGEOFF]
    br x16
.endm
.macro BOOL_HOOK name, orig, cat
    .p2align 2
    .globl _\name
_\name:
    SAVE_ARGS
    mov w0, #\cat
    bl _spk_privacy_telemetry_blocked
    cbz w0, 1f
    mov w0, #0
    ldp x8, x30, [sp, #0x40]
    add sp, sp, #0x50
    ret
1:
    RESTORE_ARGS
    adrp x16, _\orig@PAGE
    ldr x16, [x16, _\orig@PAGEOFF]
    br x16
.endm

    .text
    VOID_HOOK spk_privacy_hook_core_log_untyped, spk_privacy_orig_core_log_untyped, 0
    VOID_HOOK spk_privacy_hook_core_log_event, spk_privacy_orig_core_log_event, 0
    VOID_HOOK spk_privacy_hook_core_log_counter1, spk_privacy_orig_core_log_counter1, 0
    VOID_HOOK spk_privacy_hook_core_log_counter2, spk_privacy_orig_core_log_counter2, 0
    VOID_HOOK spk_privacy_hook_core_log_counter3, spk_privacy_orig_core_log_counter3, 0
    VOID_HOOK spk_privacy_hook_core_log_counter4, spk_privacy_orig_core_log_counter4, 0
    VOID_HOOK spk_privacy_hook_core_capture_event, spk_privacy_orig_core_capture_event, 0
    BOOL_HOOK spk_privacy_hook_core_capture_batch, spk_privacy_orig_core_capture_batch, 0
    BOOL_HOOK spk_privacy_hook_core_capture_batch_instr, spk_privacy_orig_core_capture_batch_instr, 0
    BOOL_HOOK spk_privacy_hook_core_capture_federated, spk_privacy_orig_core_capture_federated, 0
    BOOL_HOOK spk_privacy_hook_core_capture_streaming, spk_privacy_orig_core_capture_streaming, 0
    VOID_HOOK spk_privacy_hook_core_flush, spk_privacy_orig_core_flush, 0
    VOID_HOOK spk_privacy_hook_core_flush_one, spk_privacy_orig_core_flush_one, 0
    VOID_HOOK spk_privacy_hook_core_log_aggregate, spk_privacy_orig_core_log_aggregate, 0
    VOID_HOOK spk_privacy_hook_core_log_aggregate_identity, spk_privacy_orig_core_log_aggregate_identity, 0
    VOID_HOOK spk_privacy_hook_ext_log_untyped, spk_privacy_orig_ext_log_untyped, 0
    VOID_HOOK spk_privacy_hook_ext_log_counter1, spk_privacy_orig_ext_log_counter1, 0
    VOID_HOOK spk_privacy_hook_ext_log_counter2, spk_privacy_orig_ext_log_counter2, 0
    VOID_HOOK spk_privacy_hook_ext_log_counter3, spk_privacy_orig_ext_log_counter3, 0
    VOID_HOOK spk_privacy_hook_file_store_insert, spk_privacy_orig_file_store_insert, 0
    BOOL_HOOK spk_privacy_hook_file_store_insert_success, spk_privacy_orig_file_store_insert_success, 0
    VOID_HOOK spk_privacy_hook_identity_store_insert, spk_privacy_orig_identity_store_insert, 0
    BOOL_HOOK spk_privacy_hook_identity_store_insert_success, spk_privacy_orig_identity_store_insert_success, 0
    VOID_HOOK spk_privacy_hook_persistent_insert, spk_privacy_orig_persistent_insert, 0
    VOID_HOOK spk_privacy_hook_persistent_insert_event, spk_privacy_orig_persistent_insert_event, 0
    VOID_HOOK spk_privacy_hook_ig_deferred_log, spk_privacy_orig_ig_deferred_log, 0
    VOID_HOOK spk_privacy_hook_ig_deferred_log_now, spk_privacy_orig_ig_deferred_log_now, 0
    VOID_HOOK spk_privacy_hook_ig_deferred_untyped, spk_privacy_orig_ig_deferred_untyped, 0
    VOID_HOOK spk_privacy_hook_ig_deferred_counter1, spk_privacy_orig_ig_deferred_counter1, 0
    VOID_HOOK spk_privacy_hook_ig_deferred_counter2, spk_privacy_orig_ig_deferred_counter2, 0
    VOID_HOOK spk_privacy_hook_ig_deferred_counter3, spk_privacy_orig_ig_deferred_counter3, 0
    VOID_HOOK spk_privacy_hook_ig_deferred_flush, spk_privacy_orig_ig_deferred_flush, 0
    VOID_HOOK spk_privacy_hook_ig_deferred_time, spk_privacy_orig_ig_deferred_time, 0
    VOID_HOOK spk_privacy_hook_ig_deferred_orientation, spk_privacy_orig_ig_deferred_orientation, 0
    VOID_HOOK spk_privacy_hook_ig_event_collector, spk_privacy_orig_ig_event_collector, 0
    VOID_HOOK spk_privacy_hook_fb_br_provider_write, spk_privacy_orig_fb_br_provider_write, 0
    VOID_HOOK spk_privacy_hook_ig_timespent_save, spk_privacy_orig_ig_timespent_save, 0
    VOID_HOOK spk_privacy_hook_ig_timespent_save_trigger, spk_privacy_orig_ig_timespent_save_trigger, 0
    BOOL_HOOK spk_privacy_hook_fb_netconfig, spk_privacy_orig_fb_netconfig, 1
    BOOL_HOOK spk_privacy_hook_ig_netconfig, spk_privacy_orig_ig_netconfig, 1
    VOID_HOOK spk_privacy_hook_qpl_health_start, spk_privacy_orig_qpl_health_start, 2
    VOID_HOOK spk_privacy_hook_qpl_health_log, spk_privacy_orig_qpl_health_log, 2
    VOID_HOOK spk_privacy_hook_net_perf_start, spk_privacy_orig_net_perf_start, 2
    VOID_HOOK spk_privacy_hook_net_perf_req_start, spk_privacy_orig_net_perf_req_start, 2
    VOID_HOOK spk_privacy_hook_net_perf_response, spk_privacy_orig_net_perf_response, 2
    VOID_HOOK spk_privacy_hook_net_perf_size, spk_privacy_orig_net_perf_size, 2
    VOID_HOOK spk_privacy_hook_net_perf_succeed, spk_privacy_orig_net_perf_succeed, 2
    VOID_HOOK spk_privacy_hook_net_perf_fail, spk_privacy_orig_net_perf_fail, 2
    VOID_HOOK spk_privacy_hook_net_perf_cancel, spk_privacy_orig_net_perf_cancel, 2
    VOID_HOOK spk_privacy_hook_data_usage_log, spk_privacy_orig_data_usage_log, 2
    VOID_HOOK spk_privacy_hook_data_usage_log_realtime, spk_privacy_orig_data_usage_log_realtime, 2
    VOID_HOOK spk_privacy_hook_data_usage_send, spk_privacy_orig_data_usage_send, 2
    VOID_HOOK spk_privacy_hook_net_signal_avail, spk_privacy_orig_net_signal_avail, 2
    VOID_HOOK spk_privacy_hook_net_signal_nowifi, spk_privacy_orig_net_signal_nowifi, 2
    VOID_HOOK spk_privacy_hook_net_signal_noloc, spk_privacy_orig_net_signal_noloc, 2
    VOID_HOOK spk_privacy_hook_analytics_event_net_log, spk_privacy_orig_analytics_event_net_log, 2
    VOID_HOOK spk_privacy_hook_term_upload_reports, spk_privacy_orig_term_upload_reports, 3
    VOID_HOOK spk_privacy_hook_term_update_status, spk_privacy_orig_term_update_status, 3
    VOID_HOOK spk_privacy_hook_term_bg_perform, spk_privacy_orig_term_bg_perform, 3
    VOID_HOOK spk_privacy_hook_term_bg_reconcile, spk_privacy_orig_term_bg_reconcile, 3
    VOID_HOOK spk_privacy_hook_term_bg_finish_events, spk_privacy_orig_term_bg_finish_events, 3
    VOID_HOOK spk_privacy_hook_term_inproc_perform, spk_privacy_orig_term_inproc_perform, 3
    VOID_HOOK spk_privacy_hook_term_inproc_reconcile, spk_privacy_orig_term_inproc_reconcile, 3
    VOID_HOOK spk_privacy_hook_crashpad_report_process, spk_privacy_orig_crashpad_report_process, 3
    VOID_HOOK spk_privacy_hook_report_proc_qpl, spk_privacy_orig_report_proc_qpl, 3
    VOID_HOOK spk_privacy_hook_report_proc_iglog, spk_privacy_orig_report_proc_iglog, 3
    VOID_HOOK spk_privacy_hook_report_proc_blackbox, spk_privacy_orig_report_proc_blackbox, 3
    VOID_HOOK spk_privacy_hook_report_proc_gwpasan, spk_privacy_orig_report_proc_gwpasan, 3
    VOID_HOOK spk_privacy_hook_report_proc_zombie, spk_privacy_orig_report_proc_zombie, 3
    VOID_HOOK spk_privacy_hook_sdk_crash_send, spk_privacy_orig_sdk_crash_send, 3
    VOID_HOOK spk_privacy_hook_sdk_crash_observer_receive, spk_privacy_orig_sdk_crash_observer_receive, 3
    VOID_HOOK spk_privacy_hook_hang_bp_begin, spk_privacy_orig_hang_bp_begin, 3
    VOID_HOOK spk_privacy_hook_hang_bp_watchdog, spk_privacy_orig_hang_bp_watchdog, 3
    VOID_HOOK spk_privacy_hook_hang_bp_update, spk_privacy_orig_hang_bp_update, 3
    VOID_HOOK spk_privacy_hook_hang_bp_fg, spk_privacy_orig_hang_bp_fg, 3
    VOID_HOOK spk_privacy_hook_hang_bp_bg, spk_privacy_orig_hang_bp_bg, 3
    VOID_HOOK spk_privacy_hook_hang_bp_end, spk_privacy_orig_hang_bp_end, 3
    VOID_HOOK spk_privacy_hook_hang_bp_runloop, spk_privacy_orig_hang_bp_runloop, 3
    VOID_HOOK spk_privacy_hook_hang_mme_begin, spk_privacy_orig_hang_mme_begin, 3
    VOID_HOOK spk_privacy_hook_hang_mme_watchdog, spk_privacy_orig_hang_mme_watchdog, 3
    VOID_HOOK spk_privacy_hook_hang_mme_update, spk_privacy_orig_hang_mme_update, 3
    VOID_HOOK spk_privacy_hook_hang_mme_fg, spk_privacy_orig_hang_mme_fg, 3
    VOID_HOOK spk_privacy_hook_hang_mme_bg, spk_privacy_orig_hang_mme_bg, 3
    VOID_HOOK spk_privacy_hook_hang_mme_end, spk_privacy_orig_hang_mme_end, 3
    VOID_HOOK spk_privacy_hook_hang_mme_runloop, spk_privacy_orig_hang_mme_runloop, 3
    VOID_HOOK spk_privacy_hook_hang_qpl_begin, spk_privacy_orig_hang_qpl_begin, 3
    VOID_HOOK spk_privacy_hook_hang_qpl_watchdog, spk_privacy_orig_hang_qpl_watchdog, 3
    VOID_HOOK spk_privacy_hook_hang_qpl_update, spk_privacy_orig_hang_qpl_update, 3
    VOID_HOOK spk_privacy_hook_hang_qpl_fg, spk_privacy_orig_hang_qpl_fg, 3
    VOID_HOOK spk_privacy_hook_hang_qpl_bg, spk_privacy_orig_hang_qpl_bg, 3
    VOID_HOOK spk_privacy_hook_hang_qpl_end, spk_privacy_orig_hang_qpl_end, 3
    VOID_HOOK spk_privacy_hook_hang_qpl_runloop, spk_privacy_orig_hang_qpl_runloop, 3
    VOID_HOOK spk_privacy_hook_hang_qpl_marker_start, spk_privacy_orig_hang_qpl_marker_start, 3
    VOID_HOOK spk_privacy_hook_hang_qpl_check, spk_privacy_orig_hang_qpl_check, 3
    VOID_HOOK spk_privacy_hook_bug_submit1, spk_privacy_orig_bug_submit1, 4
    VOID_HOOK spk_privacy_hook_bug_submit2, spk_privacy_orig_bug_submit2, 4
    VOID_HOOK spk_privacy_hook_bug_drainer, spk_privacy_orig_bug_drainer, 4
    VOID_HOOK spk_privacy_hook_bug_wrapper_submit, spk_privacy_orig_bug_wrapper_submit, 4
    VOID_HOOK spk_privacy_hook_attr_flush, spk_privacy_orig_attr_flush, 5
    VOID_HOOK spk_privacy_hook_attr_log_error, spk_privacy_orig_attr_log_error, 5
    VOID_HOOK spk_privacy_hook_attr_sdk_log_event, spk_privacy_orig_attr_sdk_log_event, 5
    VOID_HOOK spk_privacy_hook_fbapp_log_event1, spk_privacy_orig_fbapp_log_event1, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_event2, spk_privacy_orig_fbapp_log_event2, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_event3, spk_privacy_orig_fbapp_log_event3, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_event4, spk_privacy_orig_fbapp_log_event4, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_event5, spk_privacy_orig_fbapp_log_event5, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_event6, spk_privacy_orig_fbapp_log_event6, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_internal1, spk_privacy_orig_fbapp_log_internal1, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_internal2, spk_privacy_orig_fbapp_log_internal2, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_internal3, spk_privacy_orig_fbapp_log_internal3, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_internal4, spk_privacy_orig_fbapp_log_internal4, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_internal5, spk_privacy_orig_fbapp_log_internal5, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_internal6, spk_privacy_orig_fbapp_log_internal6, 7
    VOID_HOOK spk_privacy_hook_fbapp_log_implicit, spk_privacy_orig_fbapp_log_implicit, 7
    VOID_HOOK spk_privacy_hook_fbapp_flush, spk_privacy_orig_fbapp_flush, 7
    VOID_HOOK spk_privacy_hook_fbapp_flush_reason, spk_privacy_orig_fbapp_flush_reason, 7
    VOID_HOOK spk_privacy_hook_fbapp_flush_main, spk_privacy_orig_fbapp_flush_main, 7
    VOID_HOOK spk_privacy_hook_fbapp_publish_install, spk_privacy_orig_fbapp_publish_install, 7
    VOID_HOOK spk_privacy_hook_fbapp_activate, spk_privacy_orig_fbapp_activate, 7
    VOID_HOOK spk_privacy_hook_fbapp_check_persisted, spk_privacy_orig_fbapp_check_persisted, 7
    VOID_HOOK spk_privacy_hook_fbapp_did_become_active, spk_privacy_orig_fbapp_did_become_active, 7
    VOID_HOOK spk_privacy_hook_fbapp_moving_terminating, spk_privacy_orig_fbapp_moving_terminating, 7
    VOID_HOOK spk_privacy_hook_fbapp_start_observing, spk_privacy_orig_fbapp_start_observing, 7
    VOID_HOOK spk_privacy_hook_fbstate_persist, spk_privacy_orig_fbstate_persist, 7
    VOID_HOOK spk_privacy_hook_fbdevinfo_collect_persist, spk_privacy_orig_fbdevinfo_collect_persist, 7
    VOID_HOOK spk_privacy_hook_fbdevinfo_collect_group1, spk_privacy_orig_fbdevinfo_collect_group1, 7
    VOID_HOOK spk_privacy_hook_fbsdk_bg_log, spk_privacy_orig_fbsdk_bg_log, 7
    VOID_HOOK spk_privacy_hook_fbsdk_login_start, spk_privacy_orig_fbsdk_login_start, 7
    VOID_HOOK spk_privacy_hook_fbsdk_login_end, spk_privacy_orig_fbsdk_login_end, 7
    VOID_HOOK spk_privacy_hook_fbsdk_login_auth, spk_privacy_orig_fbsdk_login_auth, 7
    VOID_HOOK spk_privacy_hook_fbsdk_login_result, spk_privacy_orig_fbsdk_login_result, 7
    VOID_HOOK spk_privacy_hook_fbsdk_login_heartbeat, spk_privacy_orig_fbsdk_login_heartbeat, 7
    VOID_HOOK spk_privacy_hook_fbsdk_login_heartbeat_timer, spk_privacy_orig_fbsdk_login_heartbeat_timer, 7
    VOID_HOOK spk_privacy_hook_fbsdk_login_switching, spk_privacy_orig_fbsdk_login_switching, 7
    VOID_HOOK spk_privacy_hook_fbsdk_login_event_params, spk_privacy_orig_fbsdk_login_event_params, 7
    VOID_HOOK spk_privacy_hook_fbsdk_login_event_result, spk_privacy_orig_fbsdk_login_event_result, 7
