#include <ruby.h>
#include <unistd.h>
#include <stdatomic.h>

static VALUE process_setpgid(VALUE self, VALUE pid, VALUE group) {
    if (setpgid(NUM2INT(pid), NUM2INT(group)) == -1) rb_sys_fail("setpgid");
    return INT2NUM(0);
}

static VALUE process_setsid(VALUE self) {
    pid_t sid = setsid();
    if (sid == -1) rb_sys_fail("setsid");
    return INT2NUM(sid);
}

static VALUE memory_barrier(VALUE self) {
    atomic_thread_fence(memory_order_seq_cst);
    return Qnil;
}

void Init_lab_process(void) {
    VALUE process = rb_path2class("Process");
    if (!rb_respond_to(process, rb_intern("setsid")))
        rb_define_singleton_method(process, "setsid", process_setsid, 0);
    if (!rb_respond_to(process, rb_intern("setpgid")))
        rb_define_singleton_method(process, "setpgid", process_setpgid, 2);
    rb_define_singleton_method(rb_define_module("LabNative"), "fence", memory_barrier, 0);
}
