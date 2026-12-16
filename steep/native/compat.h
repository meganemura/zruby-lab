#include <ruby.h>
#include <ruby/encoding.h>
#define rb_array_len RARRAY_LEN
#define rb_intern3(s,n,e) rb_intern_str(rb_enc_str_new(s,n,e))
#define rb_hash_clear(h) rb_funcall(h, rb_intern("clear"), 0)
typedef void ruby_vm_t;
#define ruby_vm_at_exit(fn) ((void)(fn))
#define rb_struct_initialize(obj,args) rb_funcall(obj,rb_intern("initialize"),1,rb_ary_entry(args,0))
#define rb_class_new_instance_kw(n,args,klass,flags) rb_funcall(rb_path2class("LabKeywords"),rb_intern("construct"),2,klass,rb_ary_new_from_values(n,args))
