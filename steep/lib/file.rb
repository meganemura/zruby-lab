class File
  unless respond_to?(:rename)
    def self.rename(from, to)
      LabNative.rename(path(from), path(to))
    end
  end

  unless method_defined?(:chmod)
    def chmod(mode)
      LabNative.fchmod(fileno, mode)
    end
  end

  unless method_defined?(:flock)
    LOCK_EX = LabNative::LOCK_EX
    LOCK_SH = LabNative::LOCK_SH
    LOCK_NB = LabNative::LOCK_NB
    LOCK_UN = LabNative::LOCK_UN

    def flock(operation)
      loop do
        result = LabNative.try_flock(fileno, operation)
        return result if result || (operation & LOCK_NB) != 0
        sleep 0.05
      end
    end
  end
end
