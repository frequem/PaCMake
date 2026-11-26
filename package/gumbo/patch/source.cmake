function(pacmake_patch packageName packageVariant packageVersion workingDirectory)
	file(COPY "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/CMakeLists.txt" DESTINATION "${workingDirectory}/")
endfunction(pacmake_patch)
