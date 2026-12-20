# SPDX-License-Identifier: Apache-2.0
# Copyright 2026 The OCX Authors

#[=[.rst:
Findocx
-------

Overview
^^^^^^^^

Finds the `OCX <https://ocx.sh>`_ CLI through the discovery of ``ocx.cmake``, which must sit next to this file.
It needs ocx 0.7.0 or later.

.. parsed-literal::

  find_package(ocx [<version>] [REQUIRED] [QUIET])

With nothing found and no permission to download, the package is not found: ``REQUIRED`` fails, a plain or ``QUIET`` call does not, and nothing is downloaded.
``OCX_BOOTSTRAP=ON`` permits the download here too.
An explicit instruction that is rejected is an error in every case: ``OCX_EXECUTABLE``, the ``OCX_INSTALL_BINARY`` pair and an inherited ``OCX_BINARY_PIN``.

Imported targets
^^^^^^^^^^^^^^^^

``ocx::ocx``
  Imported executable target (global) for the ocx binary.

Result variables
^^^^^^^^^^^^^^^^

Set on every run, also when the file is loaded again from another directory.

``ocx_FOUND``
  True when a usable ocx is found and satisfies the requested version.

``ocx_EXECUTABLE``
  Path of the ocx binary.

``ocx_VERSION``
  Version as ``X.Y.Z``, without a prerelease suffix.

``ocx_VERSION_FULL``
  Version as the binary reports it, for example ``0.7.1+20260101000000``.

``ocx_SOURCE``
  Where the binary came from: ``explicit``, ``binary``, ``pin``, ``path``, ``cache`` or ``download``.

Example
^^^^^^^

.. code-block:: cmake

  find_package(ocx 0.7 REQUIRED)

  message(STATUS "ocx ${ocx_VERSION} at ${ocx_EXECUTABLE} (${ocx_SOURCE})")
#]=]

include("${CMAKE_CURRENT_LIST_DIR}/ocx.cmake")

# A cache entry (-D, a stale tree) would show through the normal variable and pass the check below unvalidated.
foreach(__ocx_name ocx_EXECUTABLE ocx_VERSION ocx_VERSION_FULL ocx_SOURCE)
  unset(${__ocx_name})
  unset(${__ocx_name} CACHE)
endforeach()
unset(__ocx_name)
set(__ocx_reason "")

__ocx_find(__ocx_found)
if(__ocx_found)
  get_property(ocx_EXECUTABLE GLOBAL PROPERTY __OCX_EXECUTABLE)
  get_property(ocx_VERSION GLOBAL PROPERTY __OCX_VERSION)
  get_property(ocx_VERSION_FULL GLOBAL PROPERTY __OCX_VERSION_FULL)
  get_property(ocx_SOURCE GLOBAL PROPERTY __OCX_SOURCE)
else()
  get_property(__ocx_reason GLOBAL PROPERTY __OCX_NOT_FOUND)
endif()
unset(__ocx_found)

include(FindPackageHandleStandardArgs)
find_package_handle_standard_args(
  ocx
  REQUIRED_VARS ocx_EXECUTABLE
  VERSION_VAR ocx_VERSION
  REASON_FAILURE_MESSAGE "${__ocx_reason}"
)
unset(__ocx_reason)

if(ocx_FOUND)
  if(NOT CMAKE_SCRIPT_MODE_FILE)
    if(NOT TARGET ocx::ocx)
      add_executable(ocx::ocx IMPORTED GLOBAL)
    endif()
    set_target_properties(ocx::ocx PROPERTIES IMPORTED_LOCATION "${ocx_EXECUTABLE}")
  endif()
else()
  # An unmet version request leaves no result behind.
  unset(ocx_EXECUTABLE)
  unset(ocx_VERSION)
  unset(ocx_VERSION_FULL)
  unset(ocx_SOURCE)
endif()
