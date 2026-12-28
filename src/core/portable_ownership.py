"""Current physical target proof and ordinary-output admission, without native control."""

import errno
import os
from pathlib import Path
import re
import stat
import time

from portable_policy import _owned, _policy_path, check_deadline
from portable_process_identity import continuing_owner, device_number, inspect
from portable_records import _target as validate_shape, generation_key, key, read_record, target_path


def _missing(pid):
    try:
        os.kill(pid, 0)
    except OSError as error:
        return error.errno == errno.ESRCH
    return False


def _descriptor_device(fd):
    info = os.fstat(fd)
    return info.st_rdev if stat.S_ISCHR(info.st_mode) else None


def _device_missing(path):
    try:
        os.lstat(path)
    except OSError as error:
        return error.errno in {errno.ENOENT, errno.ENXIO}
    return False


def _physical(target):
    owner = target["ttyOwner"]
    return target["tty"], target["device"], generation_key(owner)


def _binding(target):
    surface = target.get("nativeSurface")
    app = surface["application"] if surface else None
    native = (app["pid"], app["startSeconds"], app["startMicroseconds"], surface["terminalID"]) if app else None
    return _physical(target), native


def _open_directory(path, deadline, parent_fd=None):
    check_deadline(deadline)
    if parent_fd is None:
        _policy_path(path / ".directory", deadline)
    name = path.name if parent_fd is not None else path
    try:
        before = os.stat(name, dir_fd=parent_fd, follow_symlinks=False)
    except FileNotFoundError:
        check_deadline(deadline)
        return None
    if not stat.S_ISDIR(before.st_mode):
        raise OSError(errno.EINVAL, "Unavailable visual directory")
    if not _owned(before):
        raise OSError(errno.EACCES, "Untrusted visual directory")
    fd = os.open(name, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC, dir_fd=parent_fd)
    try:
        opened = os.fstat(fd)
        check_deadline(deadline)
        if not stat.S_ISDIR(opened.st_mode) or not _owned(opened):
            raise OSError(errno.EACCES, "Untrusted opened visual directory")
        if (opened.st_dev, opened.st_ino) != (before.st_dev, before.st_ino):
            raise OSError(errno.ESTALE, "Changed visual directory")
        return fd
    except BaseException:
        os.close(fd)
        raise


def _same_directory(path, fd, deadline):
    check_deadline(deadline)
    current, opened = os.lstat(path), os.fstat(fd)
    if not _owned(current) or not _owned(opened):
        raise OSError(errno.EACCES, "Untrusted visual directory")
    if not stat.S_ISDIR(current.st_mode) or (current.st_dev, current.st_ino) != (opened.st_dev, opened.st_ino):
        raise OSError(errno.ESTALE, "Changed visual directory")
    check_deadline(deadline)


def _walk(path, fd, deadline, skip=None):
    with os.scandir(fd) as entries:
        for entry in entries:
            check_deadline(deadline)
            if entry.name.startswith("."):
                continue
            info = entry.stat(follow_symlinks=False)
            child = path / entry.name
            if stat.S_ISLNK(info.st_mode):
                raise OSError(errno.EINVAL, "Linked visual state")
            if stat.S_ISDIR(info.st_mode):
                if skip is not None and skip(entry.name):
                    continue
                child_fd = _open_directory(child, deadline, fd)
                if child_fd is None:
                    raise OSError(errno.ESTALE, "Changed visual directory")
                try:
                    yield from _walk(child, child_fd, deadline)
                finally:
                    os.close(child_fd)
            else:
                yield child, fd
    _same_directory(path, fd, deadline)


class Store:
    def __init__(self, runtime, policy, lookup=inspect, process_missing=_missing,
                 device=device_number, descriptor_device=_descriptor_device, clock=time.time,
                 device_missing=_device_missing):
        self.directory = Path(runtime) / "organizer"
        self.policy, self.lookup, self.process_missing = policy, lookup, process_missing
        self.device, self.descriptor_device, self.clock = device, descriptor_device, clock
        self.device_missing = device_missing

    def _lookup(self, pid, deadline):
        check_deadline(deadline)
        value = self.lookup(pid)
        check_deadline(deadline)
        return value

    def status(self, target, deadline, descriptor=None):
        check_deadline(deadline)
        try:
            validate_shape(target)
        except (ValueError, TypeError):
            return "unavailable"
        owner = self._lookup(target["ttyOwner"]["pid"], deadline)
        if owner is not None and owner["generation"] != target["ttyOwner"]:
            return "vanished"
        if owner is None:
            absent = self.process_missing(target["ttyOwner"]["pid"])
            check_deadline(deadline)
            if absent:
                return "vanished"
        number = self.device(target["tty"])
        check_deadline(deadline)
        if number is not None and number != target["device"]:
            return "vanished"
        if number is None:
            absent = self.device_missing(target["tty"])
            check_deadline(deadline)
            return "vanished" if absent else "unavailable"
        surface = target.get("nativeSurface")
        if surface is not None:
            app = self._lookup(surface["application"]["pid"], deadline)
            if app is None:
                absent = self.process_missing(surface["application"]["pid"])
                check_deadline(deadline)
                return "vanished" if absent else "unavailable"
            if app["generation"] != surface["application"]:
                return "vanished"
        if owner is None or owner["device"] != target["device"]:
            return "unavailable"
        if descriptor is not None:
            number = self.descriptor_device(descriptor)
            check_deadline(deadline)
            if number != target["device"]:
                return "unavailable"
        check_deadline(deadline)
        return "valid"

    def _dead_owner(self, name, deadline):
        """Whether a folder below a terminal's belongs to an owner that status() would call vanished, from its name alone
        (generation_key). A terminal collects hundreds of them, and reading each took longer than a render may."""
        found = re.match(r"(?:linux2_)?([0-9]{1,10})[-_]", name)
        if found is None or not 0 < int(found[1]) <= 2**31-1:
            return False
        # Most of them are gone, and that is the cheap question
        if self.process_missing(int(found[1])):
            check_deadline(deadline)
            return True
        owner = self._lookup(int(found[1]), deadline)
        return owner is not None and generation_key(owner["generation"]) != name

    def cached(self, tty, deadline, targets_only=False, identity_hints=False):
        targets, effects, descriptors = [], [], []
        path = self.directory
        try:
            parent = None
            for part in (None, "targets", key(tty)):
                if part is not None:
                    path = path / part
                fd = _open_directory(path, deadline, parent)
                if fd is None:
                    for directory, held in descriptors:
                        _same_directory(directory, held, deadline)
                    return targets, effects
                descriptors.append((path, fd))
                parent = fd
            for record_path, parent_fd in _walk(path, fd, deadline, lambda name: self._dead_owner(name, deadline)):
                filename = record_path.name
                if targets_only and filename != "target.json" and not (
                        identity_hints and filename in {"effect.json", "preview.json", "focus.json"}):
                    continue
                if filename not in {"target.json", "effect.json", "preview.json", "focus.json", "bound-intent.json"}:
                    continue
                kind = "target" if filename == "target.json" else "intent" if filename == "bound-intent.json" else "effect"
                try:
                    record = read_record(filename, kind, self.clock(), deadline, dir_fd=parent_fd)
                except ValueError:
                    if identity_hints and kind == "effect":
                        check_deadline(deadline)
                        continue
                    raise
                except OSError as error:
                    if (identity_hints and kind == "effect" and error.errno in {errno.EINVAL, errno.EFBIG}
                            and stat.S_ISREG(os.stat(filename, dir_fd=parent_fd, follow_symlinks=False).st_mode)):
                        check_deadline(deadline)
                        continue
                    raise
                if record is None:
                    raise OSError(errno.ESTALE, "Changed visual record")
                if kind == "intent":
                    saved = read_record("target.json", "target", self.clock(), deadline, dir_fd=parent_fd)
                    if saved is None:
                        # macOS removes old files in /tmp one by one: without its target it binds nothing any more
                        continue
                    target = saved["target"]
                    if (record["tty"] != target["tty"] or record.get("device") != target["device"]
                            or record.get("producer") is None or record["schema"] != saved["schema"]
                            or record["producer"].get("linuxScope") != target["ttyOwner"].get("linuxScope")):
                        raise OSError(errno.EINVAL, "Unbound visual intent")
                else:
                    target = record["target"]
                if target["tty"] != tty or record_path != target_path(self.directory, target, filename):
                    raise OSError(errno.EINVAL, "Misplaced visual record")
                if kind == "effect":
                    slot = "preview.json" if record["kind"] == "preview" else "focus.json" if record["kind"] == "focus" else "effect.json"
                    if filename != slot:
                        raise OSError(errno.EINVAL, "Misplaced visual effect")
                    effects.append((record_path, record))
                targets.append(target)
            for directory, fd in descriptors:
                _same_directory(directory, fd, deadline)
            return targets, effects
        except (ValueError, RecursionError) as error:
            raise OSError(errno.EINVAL, "Invalid cached visual state") from error
        finally:
            for _, fd in reversed(descriptors):
                os.close(fd)

    def _current(self, target, deadline, descriptor=None, targets_only=False, identity_hints=False):
        if self.status(target, deadline, descriptor) != "valid":
            raise OSError(errno.ESTALE, "Current visual target unavailable")
        targets, effects = self.cached(target["tty"], deadline, targets_only=targets_only,
                                       identity_hints=identity_hints)
        live = {_binding(target): target}
        for candidate in targets:
            status = self.status(candidate, deadline)
            if status == "unavailable":
                raise OSError(errno.EAGAIN, "Visual binding unavailable")
            if status == "valid":
                if _physical(candidate) != _physical(target):
                    raise OSError(errno.EBUSY, "Competing visual owner")
                live[_binding(candidate)] = candidate
        if len({identity[1] for identity in live if identity[1] is not None}) > 1:
            raise OSError(errno.EBUSY, "Ambiguous native surface")
        return list(live.values()), [(path, effect) for path, effect in effects if _binding(effect["target"]) in live]

    def resolve(self, tty, producer, deadline, targets_only=False, identity_hints=False):
        check_deadline(deadline)
        device = self.device(tty)
        check_deadline(deadline)
        owner = continuing_owner(producer, device, lambda pid: self._lookup(pid, deadline)) if device is not None else None
        if owner is None:
            raise OSError(errno.ESTALE, "Current TTY owner unavailable")
        plain = {"tty": tty, "device": device, "ttyOwner": owner}
        aliases, _ = self._current(plain, deadline, targets_only=targets_only, identity_hints=identity_hints)
        target = next((candidate for candidate in aliases if candidate.get("nativeSurface") is not None), plain)
        if self.status(target, deadline) != "valid":
            raise OSError(errno.ESTALE, "Visual target changed")
        check_deadline(deadline)
        return target

    def cached_target(self, tty, deadline):
        targets, _ = self.cached(tty, deadline)
        live = []
        for target in targets:
            status = self.status(target, deadline)
            if status == "unavailable":
                raise OSError(errno.EAGAIN, "Cached visual binding unavailable")
            if status == "valid":
                live.append(target)
        if not live:
            raise OSError(errno.ESTALE, "Cached visual target unavailable")
        aliases, _ = self._current(live[0], deadline)
        target = next((value for value in aliases if value.get("nativeSurface") is not None), live[0])
        if self.status(target, deadline) != "valid":
            raise OSError(errno.ESTALE, "Cached visual target changed")
        check_deadline(deadline)
        return target

    def ordinary_ownership(self, target, revision, descriptor, deadline):
        """Require the caller's shared output lock; return obsolete active records to cancel."""
        return self._ownership(target, revision, descriptor, deadline)[1]

    def reconcile_ownership(self, target, revision, descriptor, deadline, clear_selective):
        return self._ownership(target, revision, descriptor, deadline,
                               reconcile=True, clear_selective=clear_selective)

    def _ownership(self, target, revision, descriptor, deadline, reconcile=False, clear_selective=False):
        if revision is not None and not self.policy.matches(revision, deadline):
            raise OSError(errno.ESTALE, "Visual suspension revision changed")
        _, effects = self._current(target, deadline, descriptor)
        if self.policy.restricted(deadline, unavailable_disabled=revision is None):
            raise OSError(errno.EBUSY, "Native visual rule owns output")
        try:
            suspended = self.policy.suspended(deadline)
        except OSError as error:
            if revision is not None or error.errno == errno.ETIMEDOUT:
                raise
            suspended = True
        obsolete = []
        for path, effect in effects:
            check_deadline(deadline)
            if not effect["active"]:
                if effect["kind"] == "globalRestriction" and (not reconcile or not suspended):
                    obsolete.append((path, effect))
                continue
            live = effect["kind"] != "globalRestriction" and not (suspended and effect["kind"] != "preview")
            age = self.clock() - effect["heartbeatAt"]
            live = live and age >= 0 and (age < 2 if effect["kind"] == "preview" else age <= 6)
            identity = effect.get("revision")
            if live and identity is not None:
                if revision is None:
                    try:
                        live = self.policy.matches_identity((identity["device"], identity["inode"]), deadline)
                    except OSError as error:
                        if error.errno == errno.ETIMEDOUT:
                            raise
                        live = False
                else:
                    live = (identity["device"], identity["inode"]) == revision.identity
            if clear_selective or (reconcile and suspended and identity is None):
                live = False
            if live:
                controller = self._lookup(effect["controller"]["pid"], deadline)
                if controller is None:
                    absent = self.process_missing(effect["controller"]["pid"])
                    check_deadline(deadline)
                    if not absent:
                        raise OSError(errno.EAGAIN, "Visual controller unavailable")
                    live = False
                else:
                    live = controller["generation"] == effect["controller"]
            if live:
                raise OSError(errno.EBUSY, "Native visual effect owns output")
            obsolete.append((path, effect))
        if ((revision is not None and not self.policy.matches(revision, deadline))
                or self.status(target, deadline, descriptor) != "valid"):
            raise OSError(errno.ESTALE, "Visual ownership changed")
        check_deadline(deadline)
        return effects, obsolete, suspended
