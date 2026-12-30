package com.darbikhir.common.exception;

/** A service needed for this request is off or overloaded: the member can try again later. */
public class ServiceUnavailableException extends RuntimeException {

    public ServiceUnavailableException(String message) {
        super(message);
    }
}
