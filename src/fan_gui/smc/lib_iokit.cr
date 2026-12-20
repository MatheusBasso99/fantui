# Raw bindings to the parts of IOKit needed to talk to the `AppleSMC` driver.
#
# The struct layout mirrors the C `SMCKeyData_t` used by every SMC tool
# (and by CurveFan's `SMCParamStruct`): it must be exactly 80 bytes.
@[Link(framework: "IOKit")]
@[Link(framework: "CoreFoundation")]
lib LibIOKit
  KERN_SUCCESS                 = 0
  IO_RETURN_NOT_PRIVILEGED     = 0xe00002c1_u32.to_i32!
  IO_RETURN_NOT_PERMITTED      = 0xe00002e2_u32.to_i32!
  KERNEL_INDEX_SMC             =  2_u32
  SMC_CMD_READ_BYTES           =   5_u8
  SMC_CMD_WRITE_BYTES          =   6_u8
  SMC_CMD_READ_INDEX           =   8_u8
  SMC_CMD_READ_KEYINFO         =   9_u8
  SMC_RESULT_KEY_NOT_FOUND     = 132_u8
  SMC_RESULT_PERMISSION_DENIED = 135_u8

  struct SMCVersion
    major : UInt8
    minor : UInt8
    build : UInt8
    reserved : UInt8
    release : UInt16
  end

  struct SMCPLimitData
    version : UInt16
    length : UInt16
    cpu_p_limit : UInt32
    gpu_p_limit : UInt32
    mem_p_limit : UInt32
  end

  struct SMCKeyInfoData
    data_size : UInt32
    data_type : UInt32
    data_attributes : UInt8
  end

  struct SMCParam
    key : UInt32
    vers : SMCVersion
    p_limit_data : SMCPLimitData
    key_info : SMCKeyInfoData
    result : UInt8
    status : UInt8
    data8 : UInt8
    data32 : UInt32
    bytes : UInt8[32]
  end

  fun IOServiceMatching(name : LibC::Char*) : Void*
  fun IOServiceGetMatchingService(main_port : UInt32, matching : Void*) : UInt32
  fun IOServiceOpen(service : UInt32, owning_task : UInt32, type : UInt32, connect : UInt32*) : Int32
  fun IOServiceClose(connect : UInt32) : Int32
  fun IOObjectRelease(object : UInt32) : Int32
  fun IOConnectCallStructMethod(connection : UInt32, selector : UInt32,
                                input : Void*, input_size : LibC::SizeT,
                                output : Void*, output_size : LibC::SizeT*) : Int32

  $mach_task_self_ : UInt32
end
