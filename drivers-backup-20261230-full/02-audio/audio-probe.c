#include <IOKit/IOKitLib.h>
#include <mach/mach.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
int main(void){
 io_service_t s=IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("ShengAudio"));
 printf("service=%u\n",s); if(!s) return 1;
 io_connect_t c=0; kern_return_t kr=IOServiceOpen(s,mach_task_self(),0,&c);
 printf("open kr=0x%x connect=%u\n",kr,c); IOObjectRelease(s);
 if(kr) return 2;
 for(uint32_t t=0;t<5;t++){
   mach_vm_address_t a=0; mach_vm_size_t sz=0;
   kr=IOConnectMapMemory64(c,t,mach_task_self(),&a,&sz,kIOMapAnywhere);
   printf("map type=%u kr=0x%x addr=0x%llx size=%llu\n",t,kr,(unsigned long long)a,(unsigned long long)sz);
   if(!kr&&t==0&&sz>=128){ uint32_t *p=(uint32_t*)(uintptr_t)a; for(int i=0;i<32;i++) printf(" ctl[%d]=0x%08x (%u)\n",i,p[i],p[i]); }
 }
 IOServiceClose(c); printf("closed\n"); return 0;
}
