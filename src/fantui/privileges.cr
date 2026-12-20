module Fantui
  lib LibUser
    fun geteuid : LibC::UidT
    fun getegid : LibC::GidT
    fun seteuid(uid : LibC::UidT) : LibC::Int
    fun setegid(gid : LibC::GidT) : LibC::Int
    fun getpeereid(socket : LibC::Int, uid : LibC::UidT*, gid : LibC::GidT*) : LibC::Int
  end

  # Who fantui runs as, and how it avoids acting as root on the user's files.
  module Privileges
    extend self

    def root? : Bool
      LibUser.geteuid == 0
    end

    # The person behind `sudo`, if any: {uid, gid}.
    def sudo_user : {UInt32, UInt32}?
      uid = ENV["SUDO_UID"]?.try(&.to_u32?)
      gid = ENV["SUDO_GID"]?.try(&.to_u32?)
      {uid, gid} if uid && gid && uid != 0
    end

    # Runs the block with the effective uid/gid of the user behind `sudo`,
    # so files under their home are read and written with their rights.
    # Without this, a symlink planted in ~/.config could make root write
    # anywhere. Does nothing when not running as root through sudo.
    def as_real_user(&)
      user = sudo_user
      return yield unless root? && user

      uid, gid = user
      saved_gid = LibUser.getegid
      raise RuntimeError.from_errno("setegid") unless LibUser.setegid(gid) == 0
      unless LibUser.seteuid(uid) == 0
        LibUser.setegid(saved_gid)
        raise RuntimeError.from_errno("seteuid")
      end
      begin
        yield
      ensure
        LibUser.seteuid(0)
        LibUser.setegid(saved_gid)
      end
    end

    # The user logged in at the Mac's screen (owner of /dev/console).
    def console_uid : UInt32?
      File.info("/dev/console").owner_id.to_u32?
    rescue File::Error
      nil
    end

    # uid of the process on the other end of a Unix socket.
    def peer_uid(socket : IO::FileDescriptor | Socket) : UInt32?
      uid = uninitialized LibC::UidT
      gid = uninitialized LibC::GidT
      LibUser.getpeereid(socket.fd, pointerof(uid), pointerof(gid)) == 0 ? uid : nil
    end
  end
end
