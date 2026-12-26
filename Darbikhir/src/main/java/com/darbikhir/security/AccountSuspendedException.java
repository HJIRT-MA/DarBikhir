package com.darbikhir.security;

import org.springframework.security.access.AccessDeniedException;

public class AccountSuspendedException extends AccessDeniedException {

    public static final String ERROR_CODE = "ACCOUNT_SUSPENDED";

    public AccountSuspendedException() {
        super("Account is suspended");
    }
}
