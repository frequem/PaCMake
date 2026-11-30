pacmake_include(textfile)

function(pacmake_patch packageName packageVariant packageVersion workingDirectory)
	pacmake_textfile_replace("${workingDirectory}/CMakeLists.txt" "${workingDirectory}/CMakeLists.txt"
		STRING
		"IF(LEXBOR_BUILD_SHARED)" "IF(BUILD_SHARED_LIBS)"
		"IF(LEXBOR_BUILD_STATIC)" "IF(NOT BUILD_SHARED_LIBS)"
		"set(LEXBOR_LIB_NAME_STATIC \"\${LEXBOR_LIB_NAME}_static\")" "set(LEXBOR_LIB_NAME_STATIC \"\${LEXBOR_LIB_NAME}\")"
	)
endfunction(pacmake_patch)
