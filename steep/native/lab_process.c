#include <ruby.h>
#include <unistd.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <errno.h>
#include <stdio.h>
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

static VALUE file_rename(VALUE self, VALUE from, VALUE to) {
    const char *src = StringValueCStr(from);
    const char *dst = StringValueCStr(to);
    if (rename(src, dst) == -1) rb_sys_fail("rename");
    return INT2NUM(0);
}

static VALUE file_chmod(VALUE self, VALUE fd, VALUE mode) {
    if (fchmod(NUM2INT(fd), NUM2INT(mode)) == -1) rb_sys_fail("fchmod");
    return INT2NUM(0);
}

static VALUE try_flock(VALUE self, VALUE fd, VALUE operation) {
    int result = flock(NUM2INT(fd), NUM2INT(operation) | LOCK_NB);
    if (result == 0) return INT2NUM(0);
    if (errno == EWOULDBLOCK || errno == EAGAIN) return Qfalse;
    rb_sys_fail("flock");
    return Qnil;
}

static VALUE memory_barrier(VALUE self) {
    atomic_thread_fence(memory_order_seq_cst);
    return Qnil;
}

void Init_lab_process(void) {
    VALUE native = rb_define_module("LabNative");
    rb_define_const(native, "LOCK_EX", INT2NUM(LOCK_EX));
    rb_define_const(native, "LOCK_SH", INT2NUM(LOCK_SH));
    rb_define_const(native, "LOCK_NB", INT2NUM(LOCK_NB));
    rb_define_const(native, "LOCK_UN", INT2NUM(LOCK_UN));
    rb_define_singleton_method(native, "try_flock", try_flock, 2);
    rb_define_singleton_method(native, "fchmod", file_chmod, 2);
    rb_define_singleton_method(native, "rename", file_rename, 2);
    VALUE process = rb_path2class("Process");
    if (!rb_respond_to(process, rb_intern("setsid")))
        rb_define_singleton_method(process, "setsid", process_setsid, 0);
    if (!rb_respond_to(process, rb_intern("setpgid")))
        rb_define_singleton_method(process, "setpgid", process_setpgid, 2);
    rb_define_singleton_method(native, "fence", memory_barrier, 0);
}
